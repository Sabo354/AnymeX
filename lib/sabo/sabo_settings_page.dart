import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/database/database.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';

import 'sabo_extensions.dart';

import 'profile_picker.dart';
import 'profiles.dart';
import 'sabo_prefs.dart';

/// Settings → "Profile & Bibliothek".
class SaboSettingsPage extends StatefulWidget {
  const SaboSettingsPage({super.key});

  @override
  State<SaboSettingsPage> createState() => _SaboSettingsPageState();
}

class _SaboSettingsPageState extends State<SaboSettingsPage> {
  @override
  void initState() {
    super.initState();
    SaboPrefs.ensureLoaded();
  }

  Future<String?> _askName(String title, [String initial = '']) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Name'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _add() async {
    final name = await _askName('Neues Profil');
    if (name == null) return;
    await SaboProfiles.add(name);
    if (mounted) setState(() {});
  }

  Future<void> _switch(SaboProfile prof) async {
    if (prof.id == SaboProfiles.activeId) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Zu „${prof.name}“ wechseln?'),
        content: const Text(
          'Die App startet neu und lädt die Daten dieses Profils '
          '(Bibliothek, Listen, Erweiterungen, Konten, Einstellungen).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Wechseln'),
          ),
        ],
      ),
    );
    if (ok == true) await SaboProfiles.switchTo(prof.id);
  }

  Future<void> _edit(SaboProfile prof) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Umbenennen'),
              onTap: () => Navigator.pop(ctx, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Farbe ändern'),
              onTap: () => Navigator.pop(ctx, 'color'),
            ),
            if (!prof.isMain && prof.id != SaboProfiles.activeId)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.redAccent),
                title: const Text('Profil löschen'),
                subtitle: const Text('Löscht alle Daten dieses Profils'),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (action == 'rename') {
      final name = await _askName('Umbenennen', prof.name);
      if (name != null && name.trim().isNotEmpty) {
        prof.name = name.trim();
        await SaboProfiles.save();
      }
    } else if (action == 'color') {
      final i = SaboProfiles.palette.indexOf(prof.color);
      prof.color =
          SaboProfiles.palette[(i + 1) % SaboProfiles.palette.length];
      await SaboProfiles.save();
    } else if (action == 'delete') {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('„${prof.name}“ löschen?'),
          content: const Text(
            'Bibliothek, Listen, Verlauf, Erweiterungen und Einstellungen '
            'dieses Profils werden endgültig gelöscht.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Löschen'),
            ),
          ],
        ),
      );
      if (ok == true) {
        final base = await Database().getBaseDatabaseDirectory();
        if (base != null) await SaboProfiles.remove(prof, base);
      }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Bibliothek')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text('Profile', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Jedes Profil ist komplett getrennt: eigene Bibliothek, Listen, '
            'Verlauf, Erweiterungen, Konten und Einstellungen. Tippen = '
            'wechseln, lange drücken = bearbeiten.',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final prof in SaboProfiles.profiles)
                SaboProfileAvatar(
                  profile: prof,
                  size: 64,
                  active: prof.id == SaboProfiles.activeId,
                  onTap: () => _switch(prof),
                  onLongPress: () => _edit(prof),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _add,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: SizedBox(
                    width: 80,
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.outline),
                          ),
                          child: const Icon(Icons.add_rounded, size: 30),
                        ),
                        const SizedBox(height: 8),
                        const Text('Neu'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Beim Start fragen „Wer schaut?“'),
            subtitle: const Text('Nur wenn es mehr als ein Profil gibt'),
            value: SaboProfiles.askOnStart,
            onChanged: (v) async {
              SaboProfiles.askOnStart = v;
              await SaboProfiles.save();
              setState(() {});
            },
          ),
          const Divider(height: 32),
          Text('Bibliothek', style: Theme.of(context).textTheme.titleMedium),
          Obx(
            () => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kategorien als Kacheln'),
              subtitle: const Text(
                'Deine Listen als Kacheln mit Covern statt als Reiter '
                '(gilt für dieses Profil)',
              ),
              value: SaboPrefs.tiles.value,
              onChanged: SaboPrefs.setTiles,
            ),
          ),
          Obx(
            () => ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: SaboPrefs.tiles.value,
              title: const Text('Kacheln pro Reihe'),
              trailing: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 2, label: Text('2')),
                  ButtonSegment(value: 3, label: Text('3')),
                  ButtonSegment(value: 4, label: Text('4')),
                ],
                selected: {SaboPrefs.tileColumns.value},
                showSelectedIcon: false,
                onSelectionChanged: SaboPrefs.tiles.value
                    ? (v) => SaboPrefs.setTileColumns(v.first)
                    : null,
              ),
            ),
          ),
          Obx(
            () => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kapitel: neueste zuerst'),
              subtitle: const Text(
                'Die Kapitelliste beginnt oben mit dem neuesten Kapitel '
                '(auch über den Pfeil-Knopf in der Kapitelliste umschaltbar)',
              ),
              value: SaboPrefs.newestFirst.value,
              onChanged: SaboPrefs.setNewestFirst,
            ),
          ),
          const Divider(height: 32),
          Text('Erweiterungen in diesem Profil',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Manche Erweiterungen sind auf dem Gerät nur einmal installiert '
            'und erscheinen deshalb in jedem Profil. Hier legst du fest, '
            'welche dieses Profil nutzen darf. Wieder eingeschaltete '
            'erscheinen nach einem Neustart.',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          ),
          Obx(() {
            SaboExtensionFilter.revision.value;
            final sc = Get.find<SourceController>();
            Widget group(String title, ItemType type, List<dynamic> shown) {
              final all = <String, dynamic>{
                for (final x in shown) SaboExtensionFilter.keyOf(type, x): x,
              };
              SaboExtensionFilter.hiddenSeen.forEach((k, v) {
                if (k.startsWith('${type.name}:')) all[k] = v;
              });
              if (all.isEmpty) return const SizedBox.shrink();
              final entries = all.entries.toList()
                ..sort((a, b) => '${a.value.name}'
                    .toLowerCase()
                    .compareTo('${b.value.name}'.toLowerCase()));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 2),
                    child: Text(title,
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w700)),
                  ),
                  for (final e in entries)
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${e.value.name ?? '?'}'),
                      subtitle: Text('${e.value.lang ?? ''}'),
                      value: !SaboExtensionFilter.hidden.contains(e.key),
                      onChanged: (on) {
                        SaboExtensionFilter.setHidden(type, e.value, !on);
                        if (!on) {
                          if (type == ItemType.anime) {
                            SaboExtensionFilter.apply(
                                type, sc.installedExtensions);
                          } else if (type == ItemType.manga) {
                            SaboExtensionFilter.apply(
                                type, sc.installedMangaExtensions);
                          } else {
                            SaboExtensionFilter.apply(
                                type, sc.installedNovelExtensions);
                          }
                        }
                      },
                    ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                group('Anime', ItemType.anime, sc.installedExtensions),
                group('Manga', ItemType.manga, sc.installedMangaExtensions),
                group('Romane', ItemType.novel, sc.installedNovelExtensions),
              ],
            );
          }),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => SaboProfiles.switchTo(SaboProfiles.activeId),
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('App neu starten'),
            ),
          ),
          const Divider(height: 32),
          Text('Aus Zangetsu übernehmen',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'In Zangetsu: Einstellungen → Sicherung → „Für AnymeX / Mihon '
            'exportieren“. Die Datei hier im passenden Profil unter '
            'Einstellungen → Sicherung → Wiederherstellen (Mihon-Sicherung) '
            'einlesen. Vorher dieselben Erweiterungen installieren.',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
