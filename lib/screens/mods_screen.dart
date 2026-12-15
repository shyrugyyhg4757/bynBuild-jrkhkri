import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../data.dart';
import '../modrinth.dart';

class DlState {
  final String name;
  final int received;
  final int total;
  const DlState(this.name, this.received, this.total);
}

String _mb(int bytes) => (bytes / 1024 / 1024).toStringAsFixed(2);

String _fmtCount(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

class ModsScreen extends StatefulWidget {
  final Edition edition;
  final Cat cat;
  const ModsScreen({super.key, required this.edition, required this.cat});

  @override
  State<ModsScreen> createState() => _ModsScreenState();
}

class _ModsScreenState extends State<ModsScreen> {
  static const _pageSize = 20;
  final _ctrl = TextEditingController();
  List<ModHit> _hits = [];
  String _query = '';
  String? _loader; // null = all loaders
  bool _loading = false;
  bool _hasMore = false;
  bool _progressOpen = false;
  String? _error;

  // Modrinth has only Java content, so Bedrock shows no online results.
  bool get _isBedrock => widget.edition.key == 'bedrock';

  @override
  void initState() {
    super.initState();
    if (!_isBedrock) _load(reset: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _hits = [];
    });
    try {
      final hits = await Modrinth.search(
        projectType: widget.cat.projectType,
        query: _query,
        loader: widget.cat.loaders ? _loader : null,
        index: _query.isEmpty ? 'downloads' : 'relevance',
        offset: reset ? 0 : _hits.length,
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _hits = [..._hits, ...hits];
        _hasMore = hits.length == _pageSize;
      });
    } on ModrinthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _search() {
    _query = _ctrl.text.trim();
    _load(reset: true);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _closeProgress() {
    if (_progressOpen && mounted) {
      _progressOpen = false;
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  void _info(String name) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تم التحميل'),
        content: Text('$name\n\n${widget.edition.installHint}'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))],
      ),
    );
  }

  Future<void> _download(ModHit h) async {
    final progress = ValueNotifier<DlState>(DlState(h.title, 0, 0));
    _progressOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('جاري التحميل'),
        content: ValueListenableBuilder<DlState>(
          valueListenable: progress,
          builder: (_, s, __) {
            final pct = s.total > 0 ? s.received / s.total : null;
            return SizedBox(
              width: 280,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 12,
                      color: kGreen,
                      backgroundColor: kLightGreen.withOpacity(.2),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(s.total > 0 ? '${_mb(s.received)} MB / ${_mb(s.total)} MB' : 'جاري التحضير...'),
                ],
              ),
            );
          },
        ),
      ),
    );

    try {
      final mf = await Modrinth.resolveFile(
        projectId: h.id,
        loader: widget.cat.loaders ? _loader : null,
      );
      progress.value = DlState(mf.name, 0, mf.size);
      final bytes = await Modrinth.fetchBytes(
        mf.url,
        mf.size,
        (r, t) => progress.value = DlState(mf.name, r, t),
      );
      _closeProgress();

      // Save inside the app, then open the phone's "open with" list.
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/downloads');
      if (!await folder.exists()) await folder.create(recursive: true);
      final saved = File('${folder.path}/${mf.name}');
      await saved.writeAsBytes(bytes);

      final result = await OpenFilex.open(saved.path);
      if (!mounted) return;
      if (result.type == ResultType.done) {
        _info(mf.name);
      } else {
        _snack('تم الحفظ، لكن ما فيه تطبيق يفتح هذا الملف');
      }
    } on ModrinthException catch (e) {
      _closeProgress();
      _snack(e.message);
    } catch (e) {
      _closeProgress();
      _snack('تعذّر التحميل: $e');
    } finally {
      progress.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.cat.title} · ${widget.edition.title}')),
      body: Column(
        children: [
          if (!_isBedrock)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _ctrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'ابحث في ${widget.cat.title}...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _search),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          if (widget.cat.loaders && !_isBedrock)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final l in <(String?, String)>[(null, 'الكل'), ...kLoaders])
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(l.$2),
                        selected: _loader == l.$1,
                        selectedColor: kLightGreen.withOpacity(.35),
                        onSelected: (_) {
                          setState(() => _loader = l.$1);
                          _load(reset: true);
                        },
                      ),
                    ),
                ],
              ),
            ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_isBedrock) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'ما فيه مصدر مودات بيدروك متصل حالياً.\nالمصدر الحالي فيه مودات جافا فقط، فما عرضت شي عشان ما تحمل ملف ما يشتغل.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_error != null && _hits.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => _load(reset: true), child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    }
    if (_loading && _hits.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: kGreen));
    }
    if (_hits.isEmpty) return const Center(child: Text('ما لقيت نتائج'));
    return RefreshIndicator(
      color: kGreen,
      onRefresh: () => _load(reset: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          for (final h in _hits) _card(h),
          if (_hasMore)
            Center(
              child: TextButton(
                onPressed: _loading ? null : () => _load(reset: false),
                child: Text(_loading ? '...' : 'عرض المزيد'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(ModHit h) {
    final icon = Icon(widget.cat.icon, color: kGreen);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: SizedBox(
          width: 48,
          height: 48,
          child: h.iconUrl != null
              ? Image.network(h.iconUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => icon)
              : icon,
        ),
        title: Text(h.title,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(h.description, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.download_rounded, size: 14, color: kGreen),
                const SizedBox(width: 4),
                Text(_fmtCount(h.downloads), style: TextStyle(fontSize: 12, color: Colors.grey[700])),
              ],
            ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'تحميل',
          icon: const Icon(Icons.cloud_download, color: kGreen),
          onPressed: () => _download(h),
        ),
      ),
    );
  }
}
