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
  final links = <String>{
    for (final r in read)
      if (r.link != null && r.link!.isNotEmpty) r.link!,
  };
  final numbers = <double>{
    for (final r in read)
      if (r.number != null) r.number!,
  };
  // Same chapter number from several scanlators counts once.
  final open = <String>{};
  for (final c in chapters) {
    if (c.link != null && links.contains(c.link)) continue;
    if (c.number != null && numbers.contains(c.number)) continue;
    open.add(c.number?.toString() ?? c.link ?? c.title ?? '');
  }
  _unreadMemo[m] = open.length;
  return open.length;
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
