import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kAppName = 'Syria Craft';
const kGreen = Color(0xFF2E7D32);
const kLightGreen = Color(0xFF66BB6A);

/// A category inside an edition. projectType is the Modrinth project type.
class Cat {
  final String key;
  final String title;
  final String description;
  final IconData icon;
  final String projectType;
  final bool loaders; // show Fabric/Forge/... filter
  const Cat({
    required this.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.projectType,
    this.loaders = false,
  });
}

class Edition {
  final String key;
  final String title;
  final String subtitle;
  final String installHint;
  final IconData icon;
  final List<Cat> cats;
  const Edition({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.installHint,
    required this.icon,
    required this.cats,
  });
}

const kLoaders = <(String, String)>[
  ('fabric', 'Fabric'),
  ('forge', 'Forge'),
  ('neoforge', 'NeoForge'),
  ('quilt', 'Quilt'),
];

const javaEdition = Edition(
  key: 'java',
  title: 'Java',
  subtitle: 'ماينكرافت جافا على الكمبيوتر أو اللانشر',
  installHint: 'انسخ الملف إلى مجلد mods أو resourcepacks أو shaderpacks داخل اللانشر اللي تستخدمه في Minecraft Java.',
  icon: Icons.computer,
  cats: [
    Cat(
      key: 'mods',
      title: 'Mods',
      description: 'إضافات تغيّر اللعبة، وتحتاج لودر مثل Fabric أو Forge.',
      icon: Icons.extension,
      projectType: 'mod',
      loaders: true,
    ),
    Cat(
      key: 'resourcepacks',
      title: 'Resource Packs',
      description: 'تغيير شكل الأرض والمخلوقات والواجهة.',
      icon: Icons.texture,
      projectType: 'resourcepack',
    ),
    Cat(
      key: 'shaders',
      title: 'Shaders',
      description: 'إضاءة وظلال ومياه أجمل، وتحتاج لودر Iris أو OptiFine.',
      icon: Icons.wb_sunny,
      projectType: 'shader',
    ),
  ],
);

const bedrockEdition = Edition(
  key: 'bedrock',
  title: 'Bedrock',
  subtitle: 'ماينكرافت بيدروك على الجوال أو الويندوز',
  installHint: 'الملف محفوظ بصيغة mcpack. افتحه من مدير الملفات واختر Minecraft لاستيراده.',
  icon: Icons.phone_android,
  cats: [
    Cat(
      key: 'mods',
      title: 'Mods',
      description: 'إضافات للعبة بيدروك بصيغة mcpack.',
      icon: Icons.extension,
      projectType: 'mod',
    ),
    Cat(
      key: 'resourcepacks',
      title: 'Resource Packs',
      description: 'تغيير شكل الأرض والمخلوقات والواجهة.',
      icon: Icons.texture,
      projectType: 'resourcepack',
    ),
    Cat(
      key: 'shaders',
      title: 'Shaders',
      description: 'شيدرات للعبة بيدروك.',
      icon: Icons.wb_sunny,
      projectType: 'shader',
    ),
  ],
);

const editions = [javaEdition, bedrockEdition];

class AppNotice {
  final String title;
  final String body;
  final int at;
  final bool read;
  const AppNotice({required this.title, required this.body, required this.at, this.read = false});

  AppNotice markRead() => AppNotice(title: title, body: body, at: at, read: true);

  Map<String, dynamic> toJson() => {'title': title, 'body': body, 'at': at, 'read': read};

  factory AppNotice.fromJson(Map<String, dynamic> j) => AppNotice(
        title: j['title'] as String,
        body: j['body'] as String,
        at: j['at'] as int,
        read: (j['read'] as bool?) ?? false,
      );
}

/// Settings and notifications, saved on this phone only.
class Store {
  static Future<SharedPreferences> _p() => SharedPreferences.getInstance();

  static Future<bool> notificationsEnabled() async {
    return (await _p()).getBool('notif_on') ?? true;
  }

  static Future<void> setNotificationsEnabled(bool v) async {
    await (await _p()).setBool('notif_on', v);
  }

  static Future<List<AppNotice>> notices() async {
    final raw = (await _p()).getString('notices');
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((e) => AppNotice.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<void> _saveNotices(List<AppNotice> list) async {
    await (await _p()).setString('notices', jsonEncode(list.map((n) => n.toJson()).toList()));
  }

  static Future<int> unreadCount() async {
    return (await notices()).where((n) => !n.read).length;
  }

  static Future<void> addNotices(List<AppNotice> items) async {
    final list = await notices();
    list.insertAll(0, items);
    if (list.length > 100) list.removeRange(100, list.length);
    await _saveNotices(list);
  }

  static Future<void> markAllRead() async {
    final list = (await notices()).map((n) => n.markRead()).toList();
    await _saveNotices(list);
  }

  static Future<void> clearNotices() async {
    await _saveNotices([]);
  }

  /// Returns null on the very first check, so existing mods don't notify.
  static Future<Set<String>?> seenMods() async {
    final raw = (await _p()).getStringList('seen_mods');
    return raw?.toSet();
  }

  static Future<void> saveSeenMods(Set<String> ids) async {
    final list = ids.toList();
    if (list.length > 300) list.removeRange(0, list.length - 300);
    await (await _p()).setStringList('seen_mods', list);
  }
}
