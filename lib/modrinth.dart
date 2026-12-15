import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class ModrinthException implements Exception {
  final String message;
  ModrinthException(this.message);
  @override
  String toString() => message;
}

class ModHit {
  final String id;
  final String title;
  final String description;
  final String? iconUrl;
  final int downloads;

  const ModHit({
    required this.id,
    required this.title,
    required this.description,
    required this.iconUrl,
    required this.downloads,
  });

  factory ModHit.fromJson(Map<String, dynamic> j) => ModHit(
        id: j['project_id'] as String,
        title: (j['title'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
        iconUrl: j['icon_url'] as String?,
        downloads: (j['downloads'] as num?)?.toInt() ?? 0,
      );
}

class ModFile {
  final String name;
  final String url;
  final int size;
  const ModFile({required this.name, required this.url, required this.size});
}

/// Public Modrinth API. No key needed.
class Modrinth {
  static const _ua = 'SyriaCraft/1.2 (mobile app)';

  static Future<String> _get(Uri uri) async {
    late http.Response res;
    try {
      res = await http.get(uri, headers: {'User-Agent': _ua}).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ModrinthException('تعذّر الاتصال. تأكد من الإنترنت');
    }
    if (res.statusCode != 200) throw ModrinthException('خطأ من الخدمة (${res.statusCode})');
    return utf8.decode(res.bodyBytes);
  }

  static Future<List<ModHit>> search({
    required String projectType,
    String query = '',
    String? loader,
    String index = 'relevance', // relevance | downloads | newest
    int offset = 0,
    int limit = 20,
  }) async {
    final facets = <List<String>>[
      ['project_type:$projectType'],
      if (loader != null) ['categories:$loader'],
    ];
    final uri = Uri.https('api.modrinth.com', '/v2/search', {
      'query': query,
      'facets': jsonEncode(facets),
      'index': index,
      'offset': '$offset',
      'limit': '$limit',
    });
    final data = jsonDecode(await _get(uri)) as Map<String, dynamic>;
    return (data['hits'] as List).map((e) => ModHit.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Finds the newest matching file for a project (no download yet).
  static Future<ModFile> resolveFile({required String projectId, String? loader}) async {
    final params = <String, String>{};
    if (loader != null) params['loaders'] = jsonEncode([loader]);
    final uri = Uri.https('api.modrinth.com', '/v2/project/$projectId/version', params);
    final versions = jsonDecode(await _get(uri)) as List;
    if (versions.isEmpty) throw ModrinthException('ما فيه نسخة متوافقة مع هذا الاختيار');
    final files = (versions.first['files'] as List).cast<Map<String, dynamic>>();
    final f = files.firstWhere((x) => x['primary'] == true, orElse: () => files.first);
    return ModFile(
      name: f['filename'] as String,
      url: f['url'] as String,
      size: (f['size'] as num?)?.toInt() ?? 0,
    );
  }

  /// Downloads the file and reports progress as bytes arrive.
  static Future<Uint8List> fetchBytes(
    String url,
    int expectedSize,
    void Function(int received, int total) onProgress,
  ) async {
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url))..headers['User-Agent'] = _ua;
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw ModrinthException('فشل التحميل (${res.statusCode})');
      final total = res.contentLength ?? expectedSize;
      final builder = BytesBuilder(copy: false);
      var received = 0;
      await for (final chunk in res.stream) {
        builder.add(chunk);
        received += chunk.length;
        onProgress(received, total > 0 ? total : received);
      }
      return builder.takeBytes();
    } on ModrinthException {
      rethrow;
    } catch (_) {
      throw ModrinthException('فشل التحميل. تأكد من الإنترنت');
    } finally {
      client.close();
    }
  }
}
