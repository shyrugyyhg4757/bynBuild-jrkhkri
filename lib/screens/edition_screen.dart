import 'package:flutter/material.dart';
import '../data.dart';
import 'mods_screen.dart';

class EditionScreen extends StatelessWidget {
  final Edition edition;
  const EditionScreen({super.key, required this.edition});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(edition.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kLightGreen.withOpacity(.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(edition.subtitle, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 16),
          for (final c in edition.cats)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),
                leading: CircleAvatar(
                  backgroundColor: kGreen,
                  child: Icon(c.icon, color: Colors.white),
                ),
                title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(c.description),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ModsScreen(edition: edition, cat: c)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
