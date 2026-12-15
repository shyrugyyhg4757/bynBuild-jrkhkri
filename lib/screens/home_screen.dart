import 'dart:async';

import 'package:flutter/material.dart';
import '../data.dart';
import '../modrinth.dart';
import '../widgets/wave.dart';
import 'edition_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _unread = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _check();
    _timer = Timer.periodic(const Duration(minutes: 10), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Checks Modrinth for newly published mods and stores a notice for each one.
  Future<void> _check() async {
    try {
      if (await Store.notificationsEnabled()) {
        final hits = await Modrinth.search(projectType: 'mod', index: 'newest', limit: 10);
        final seen = await Store.seenMods();
        if (seen == null) {
          await Store.saveSeenMods(hits.map((h) => h.id).toSet());
        } else {
          final fresh = hits.where((h) => !seen.contains(h.id)).toList();
          if (fresh.isNotEmpty) {
            final now = DateTime.now().millisecondsSinceEpoch;
            await Store.addNotices([
              for (final h in fresh)
                AppNotice(title: 'مود جديد: ${h.title}', body: h.description, at: now),
            ]);
            await Store.saveSeenMods({...seen, ...hits.map((h) => h.id)});
          }
        }
      }
    } catch (_) {
      // No internet or Modrinth is down: try again on the next check.
    }
    final n = await Store.unreadCount();
    if (mounted) setState(() => _unread = n);
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    _check();
  }

  Future<void> _openSettings() async {
    var on = await Store.notificationsEnabled();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('الإعدادات'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: kGreen,
                title: const Text('الإشعارات'),
                subtitle: const Text('تنبيه عند نزول مود جديد'),
                value: on,
                onChanged: (v) async {
                  await Store.setNotificationsEnabled(v);
                  setDialog(() => on = v);
                },
              ),
              TextButton.icon(
                onPressed: () async {
                  await Store.clearNotices();
                  if (mounted) setState(() => _unread = 0);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                },
                icon: const Icon(Icons.delete_sweep),
                label: const Text('مسح الإشعارات'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(kAppName),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: _openNotifications,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none),
                if (_unread > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: CircleAvatar(
                      radius: 8,
                      backgroundColor: Colors.red,
                      child: Text('$_unread', style: const TextStyle(fontSize: 10, color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(tooltip: 'الإعدادات', icon: const Icon(Icons.settings), onPressed: _openSettings),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          WaveHeader(
            height: 210,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/icon.png', width: 84, height: 84),
                const SizedBox(height: 8),
                Text(kAppName,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                const Text('اختر نسخة اللعبة', style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final e in editions)
                  Card(
                    color: kGreen,
                    margin: const EdgeInsets.only(bottom: 14),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(18),
                      leading: CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.white,
                        child: Icon(e.icon, color: kGreen, size: 30),
                      ),
                      title: Text(e.title,
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                      subtitle: Text(e.subtitle, style: const TextStyle(color: Colors.white70)),
                      trailing: const Icon(Icons.chevron_left, color: Colors.white),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => EditionScreen(edition: e)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
