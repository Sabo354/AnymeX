import 'package:anymex/database/kv_helper.dart';
import 'package:get/get.dart';

/// Sabo settings (stored per profile, in the profile's own database).
enum SaboKeys { saboLibraryTiles, saboLibraryTileColumns, saboChaptersNewestFirst }

class SaboPrefs {
  SaboPrefs._();

  /// Reactive mirrors so the library rebuilds when the switches change.
  static final RxBool tiles = false.obs;
  static final RxInt tileColumns = 2.obs;

  /// Chapter lists start with the newest chapter (default on).
  static final RxBool newestFirst = true.obs;

  /// Tile view: a list is open (true) or the tile overview shows (false).
  static final RxBool tileOpen = false.obs;

  static bool _loaded = false;

  static void ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    try {
      tiles.value = SaboKeys.saboLibraryTiles.get<bool>(false);
      final c = SaboKeys.saboLibraryTileColumns.get<int>(2);
      tileColumns.value = c < 2 || c > 4 ? 2 : c;
      newestFirst.value = SaboKeys.saboChaptersNewestFirst.get<bool>(true);
    } catch (_) {}
  }

  static void setTiles(bool v) {
    tiles.value = v;
    tileOpen.value = false;
    SaboKeys.saboLibraryTiles.set<bool>(v);
  }

  static void setNewestFirst(bool v) {
    newestFirst.value = v;
    SaboKeys.saboChaptersNewestFirst.set<bool>(v);
  }

  static void setTileColumns(int v) {
    tileColumns.value = v;
    SaboKeys.saboLibraryTileColumns.set<int>(v);
  }
}
