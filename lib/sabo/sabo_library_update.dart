import 'dart:async';

import 'package:anymex/controllers/offline/offline_storage_controller.dart';
import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/database/isar_models/offline_media.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart'
    as d;
import 'package:get/get.dart';

import 'sabo_chapters.dart';

/// Mihon-style library update: loads the chapter list of each manga from
/// its source in the background (3 at a time) and stores it, so the unread
/// numbers and "Ungelesen" sort are current.
class SaboLibraryUpdate {
  SaboLibraryUpdate._();

  static final RxBool running = false.obs;
  static final RxDouble progress = 0.0.obs;

  static dynamic _sourceFor(OfflineMedia m) {
    final sc = Get.find<SourceController>();
    final id = m.mediaId ?? '';
    final sticky = DynamicKeys.stickySource.get<String?>(id);
    if (sticky != null) {
      final s = sc.findSourceById(sticky, d.ItemType.manga);
      if (s != null) return s;
    }
    final name = m.currentChapter?.sourceName ??
        (m.chapters?.isNotEmpty == true ? m.chapters!.first.sourceName : null);
    if (name != null && name.isNotEmpty) {
      final s = sc.installedMangaExtensions
          .firstWhereOrNull((x) => x.name == name);
      if (s != null) return s;
    }
    return sc.saboDefaultSource(d.ItemType.manga);
  }

  /// The title's own page on its source (titles imported from Mihon or
  /// opened from a source); AniList-only entries have a numeric id instead.
  static String? _linkOf(OfflineMedia m) {
    final id = m.mediaId;
    if (id == null || id.isEmpty || int.tryParse(id) != null) return null;
    return id;
  }

  static Future<void> run(List<OfflineMedia> items, {String? label}) async {
    if (running.value) {
      snackBar('Aktualisierung läuft schon …');
      return;
    }
    final jobs = <(OfflineMedia, dynamic, String)>[];
    var skipped = 0;
    for (final m in items) {
      final link = _linkOf(m);
      final src = _sourceFor(m);
      if (link == null || src == null) {
        skipped++;
        continue;
      }
      jobs.add((m, src, link));
    }
    if (jobs.isEmpty) {
      snackBar('Nichts zu aktualisieren');
      return;
    }
    running.value = true;
    progress.value = 0;
    final what = label == null ? 'Bibliothek' : '„$label“';
    snackBar('$what wird aktualisiert (${jobs.length} Titel) …');
    var next = 0, done = 0, newTotal = 0, titlesWithNew = 0, failed = 0;

    Future<void> worker() async {
      while (next < jobs.length) {
        final (m, src, link) = jobs[next++];
        try {
          final Future<dynamic> call =
              src.methods.getDetail(d.DMedia.withUrl(link));
          final data = await call.timeout(const Duration(seconds: 40));
          final chapters = Media.fromDManga(data as d.DMedia, d.ItemType.manga)
                  .altMediaContent ??
              [];
          final n = await saboStoreChapters(m.mediaId!, chapters);
          if (n > 0) {
            newTotal += n;
            titlesWithNew++;
          }
        } catch (_) {
          failed++;
        }
        done++;
        progress.value = done / jobs.length;
      }
    }

    try {
      await Future.wait([for (var i = 0; i < 3; i++) worker()]);
      Get.find<OfflineStorageController>().update();
    } finally {
      running.value = false;
    }
    final parts = <String>[
      newTotal > 0
          ? '$newTotal neue Kapitel in $titlesWithNew Titeln'
          : 'keine neuen Kapitel',
      if (failed > 0) '$failed nicht erreichbar',
      if (skipped > 0) '$skipped ohne Quelle übersprungen',
    ];
    snackBar('$what aktualisiert: ${parts.join(', ')}');
  }
}
