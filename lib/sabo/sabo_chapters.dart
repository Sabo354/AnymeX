import 'package:anymex/controllers/offline/offline_storage_controller.dart';
import 'package:anymex/database/isar_models/chapter.dart';
import 'package:anymex/database/isar_models/offline_media.dart';
import 'package:anymex/main.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';

bool _same(Chapter a, Chapter b) =>
    (a.link != null && a.link!.isNotEmpty && a.link == b.link) ||
    (a.number != null && a.number == b.number);

/// Marks [selected] chapters read or unread in one database write.
/// AnymeX counts a chapter as read when it is in the title's read history,
/// so "read" adds a finished entry and "unread" removes it.
Future<void> saboSetChaptersRead({
  required Media media,
  required List<Chapter> all,
  required List<Chapter> selected,
  required bool read,
}) async {
  final store = Get.find<OfflineStorageController>();
  var m = store.getMangaById(media.id) ?? store.getNovelById(media.id);
  if (m == null && read) {
    await store.addOrUpdateManga(media, all, null);
    m = store.getMangaById(media.id);
  }
  if (m == null) return;
  final target = m;
  final now = DateTime.now().millisecondsSinceEpoch;
  await isar.writeTxn(() async {
    final list = List<Chapter>.from(target.readChapters ?? const <Chapter>[]);
    if (read) {
      for (final c in selected) {
        if (list.any((r) => _same(r, c))) continue;
        list.add(Chapter(
          link: c.link,
          title: c.title,
          number: c.number,
          scanlator: c.scanlator,
          releaseDate: c.releaseDate,
          pageNumber: 1,
          totalPages: 1,
          lastReadTime: now,
          sourceName: c.sourceName,
        ));
      }
    } else {
      list.removeWhere((r) => selected.any((c) => _same(r, c)));
    }
    target.readChapters = list;
    await isar.offlineMedias.put(target);
  });
  store.update();
}

/// Unread count of a saved title from its stored chapter list (null when
/// the list was never loaded). Cached per object, so library scrolling
/// doesn't recount.
final Expando<int> _unreadMemo = Expando<int>();

int? saboUnreadCount(OfflineMedia m) {
  final cached = _unreadMemo[m];
  if (cached != null) return cached;
  final chapters = m.chapters;
  if (chapters == null || chapters.isEmpty) return null;
  final read = m.readChapters ?? const <Chapter>[];
  // Like the details page ("27 / 93, next 28"): everything after the
  // furthest chapter read counts as open.
  double maxRead = m.currentChapter?.number ?? -1;
  for (final r in read) {
    final n = r.number;
    if (n != null && n > maxRead) maxRead = n;
  }
  final links = <String>{
    for (final r in read)
      if (r.link != null && r.link!.isNotEmpty) r.link!,
  };
  // Same chapter number from several scanlators counts once.
  final open = <String>{};
  for (final c in chapters) {
    final n = c.number;
    if (n != null) {
      if (n > maxRead) open.add('n$n');
    } else if (c.link == null || !links.contains(c.link)) {
      open.add('l${c.link ?? c.title}');
    }
  }
  _unreadMemo[m] = open.length;
  return open.length;
}

/// Saves a freshly loaded chapter list into the library entry (when the
/// title is in the library and the list changed). Returns how many chapters
/// are new compared with the stored list.
Future<int> saboStoreChapters(String mediaId, List<Chapter> chapters) async {
  if (chapters.isEmpty) return 0;
  final store = Get.find<OfflineStorageController>();
  final m = store.getMangaById(mediaId);
  if (m == null) return 0;
  final old = m.chapters ?? const <Chapter>[];
  String key(Chapter c) =>
      (c.link != null && c.link!.isNotEmpty) ? c.link! : 'n${c.number}';
  final oldKeys = {for (final c in old) key(c)};
  final newCount =
      old.isEmpty ? 0 : chapters.where((c) => !oldKeys.contains(key(c))).length;
  if (old.length == chapters.length && newCount == 0) return 0;
  await isar.writeTxn(() async {
    m.chapters = chapters;
    m.totalChapters = chapters.length.toString();
    await isar.offlineMedias.put(m);
  });
  store.update();
  return newCount;
}

final Expando<int> _unwatchedMemo = Expando<int>();

/// Anime: episodes not yet watched (null when the list was never loaded).
int? saboUnwatchedCount(OfflineMedia m) {
  final cached = _unwatchedMemo[m];
  if (cached != null) return cached;
  final eps = m.episodes;
  if (eps == null || eps.isEmpty) return null;
  final seen = m.watchedEpisodes ?? const [];
  final links = <String>{
    for (final w in seen)
      if (w.link != null && w.link!.isNotEmpty) w.link!,
  };
  final numbers = <String>{
    for (final w in seen)
      if (w.number.isNotEmpty) w.number,
  };
  var open = 0;
  for (final e in eps) {
    if (e.link != null && links.contains(e.link)) continue;
    if (e.number.isNotEmpty && numbers.contains(e.number)) continue;
    open++;
  }
  _unwatchedMemo[m] = open;
  return open;
}
