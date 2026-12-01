import 'dart:async';

import 'package:flutter/material.dart';

import 'profiles.dart';

/// "Wer schaut?" — shown before any database is opened when there is more
/// than one profile. Runs as its own small app; returns when one is picked.
Future<void> showSaboProfilePickerIfNeeded() async {
  if (SaboProfiles.profiles.length < 2 || !SaboProfiles.askOnStart) return;
  final done = Completer<void>();
  runApp(_PickerApp(onPicked: (id) async {
    SaboProfiles.activeId = id;
    await SaboProfiles.save();
    if (!done.isCompleted) done.complete();
  }));
  await done.future;
}

class _PickerApp extends StatelessWidget {
  const _PickerApp({required this.onPicked});
  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        backgroundColor: const Color(0xFF0E0E12),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Wer schaut?',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 32),
                  Wrap(
                    spacing: 24,
                    runSpacing: 24,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final prof in SaboProfiles.profiles)
                        SaboProfileAvatar(
                          profile: prof,
                          size: 96,
                          active: prof.id == SaboProfiles.activeId,
                          onTap: () => onPicked(prof.id),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SaboProfileAvatar extends StatelessWidget {
  const SaboProfileAvatar({
    super.key,
    required this.profile,
    this.size = 72,
    this.active = false,
    this.onTap,
    this.onLongPress,
  });

  final SaboProfile profile;
  final double size;
  final bool active;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final letter =
        profile.name.trim().isEmpty ? '?' : profile.name.trim()[0].toUpperCase();
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          width: size + 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: Color(profile.color),
                  borderRadius: BorderRadius.circular(size * 0.22),
                  border: active
                      ? Border.all(color: Colors.white, width: 3)
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  letter,
                  style: TextStyle(
                    fontSize: size * 0.42,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                profile.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
