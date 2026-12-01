import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// One Sabo profile. Every profile has its OWN database (library, lists,
/// history, settings, extensions, accounts) — the main profile keeps the
/// original location, so existing data stays where it was.
class SaboProfile {
  SaboProfile({required this.id, required this.name, required this.color});

  final String id;
  String name;
  int color;

  bool get isMain => id == SaboProfiles.mainId;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': color};

  static SaboProfile fromJson(Map<String, dynamic> m) => SaboProfile(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? 'Profil',
        color: (m['color'] as num?)?.toInt() ?? 0xFF6C63FF,
      );
}

/// Profile list + the active one, kept in a small JSON file outside every
/// profile's database (it has to be read before a database is opened).
class SaboProfiles {
  SaboProfiles._();

  static const String mainId = 'main';
  static const List<int> palette = [
    0xFF6C63FF, 0xFFE53935, 0xFF43A047, 0xFFFB8C00,
    0xFF1E88E5, 0xFF8E24AA, 0xFF00ACC1, 0xFFF4511E,
  ];

  static List<SaboProfile> profiles = [
    SaboProfile(id: mainId, name: 'Hauptprofil', color: palette[0]),
  ];
  static String activeId = mainId;
  static bool askOnStart = true;
  static File? _file;

  static SaboProfile get active =>
      profiles.firstWhere((x) => x.id == activeId, orElse: () => profiles.first);

  static Future<File> _f() async {
    if (_file != null) return _file!;
    final dir = await getApplicationSupportDirectory();
    return _file = File(p.join(dir.path, 'sabo_profiles.json'));
  }

  static Future<void> load() async {
    try {
      final f = await _f();
      if (!await f.exists()) return;
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final list = [
        for (final x in (m['profiles'] as List? ?? const []))
          SaboProfile.fromJson(Map<String, dynamic>.from(x as Map)),
      ];
      if (list.isEmpty || !list.any((x) => x.isMain)) {
        list.insert(0, SaboProfile(id: mainId, name: 'Hauptprofil', color: palette[0]));
      }
      profiles = list;
      activeId = (m['active'] as String?) ?? mainId;
      if (!profiles.any((x) => x.id == activeId)) activeId = mainId;
      askOnStart = (m['askOnStart'] as bool?) ?? true;
    } catch (_) {}
  }

  static Future<void> save() async {
    try {
      final f = await _f();
      await f.writeAsString(jsonEncode({
        'profiles': [for (final x in profiles) x.toJson()],
        'active': activeId,
        'askOnStart': askOnStart,
      }));
    } catch (_) {}
  }

  /// Database folder of the active profile: the original folder for the main
  /// profile, a sub folder per other profile.
  static Directory dirFor(Directory base) {
    if (activeId == mainId) return base;
    final d = Directory(p.join(base.path, 'sabo_profiles', activeId));
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static Future<SaboProfile> add(String name) async {
    final id = 'p${DateTime.now().millisecondsSinceEpoch}';
    final prof = SaboProfile(
      id: id,
      name: name.trim().isEmpty ? 'Profil ${profiles.length + 1}' : name.trim(),
      color: palette[profiles.length % palette.length],
    );
    profiles.add(prof);
    await save();
    return prof;
  }

  /// Removes a profile and all of its data (never the main profile, never
  /// the one in use).
  static Future<void> remove(SaboProfile prof, Directory base) async {
    if (prof.isMain || prof.id == activeId) return;
    profiles.removeWhere((x) => x.id == prof.id);
    await save();
    try {
      final d = Directory(p.join(base.path, 'sabo_profiles', prof.id));
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }

  static const MethodChannel _restart = MethodChannel('sabo/restart');

  /// Makes [id] the active profile and restarts the app into it.
  static Future<void> switchTo(String id) async {
    activeId = id;
    await save();
    if (Platform.isAndroid) {
      try {
        await _restart.invokeMethod('restart');
        return;
      } catch (_) {}
    }
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        await Process.start(
          Platform.resolvedExecutable,
          const [],
          mode: ProcessStartMode.detached,
        );
      } catch (_) {}
    }
    exit(0);
  }
}
