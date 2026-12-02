import 'package:anymex/database/kv_helper.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:get/get.dart';

enum SaboExtKeys { saboHiddenExtensions }

/// Which installed extensions this profile may use. Some extensions are
/// installed once per device (Android runtime), so every profile sees them —
/// this hides the ones a profile shouldn't have. Stored per profile.
class SaboExtensionFilter {
  SaboExtensionFilter._();

  static Set<String>? _hidden;

  /// Hidden extensions seen this session (so settings can list them again).
  static final Map<String, dynamic> hiddenSeen = {};

  /// Bumped when the hidden set changes (settings page rebuilds).
  static final RxInt revision = 0.obs;

  static String keyOf(ItemType type, dynamic s) =>
      '${type.name}:${s.id ?? s.name ?? ''}';

  static Set<String> get hidden {
    if (_hidden != null) return _hidden!;
    try {
      _hidden = SaboExtKeys.saboHiddenExtensions
          .get<List<String>>(<String>[])
          .toSet();
    } catch (_) {
      _hidden = <String>{};
    }
    return _hidden!;
  }

  static bool isHidden(ItemType type, dynamic s) =>
      hidden.contains(keyOf(type, s));

  static void setHidden(ItemType type, dynamic s, bool value) {
    final k = keyOf(type, s);
    if (value) {
      hidden.add(k);
      hiddenSeen[k] = s;
    } else {
      hidden.remove(k);
    }
    SaboExtKeys.saboHiddenExtensions.set<List<String>>(hidden.toList());
    revision.value++;
  }

  /// Removes this profile's hidden extensions from an installed list
  /// (no-op when nothing is hidden, so it costs nothing normally).
  static void apply(ItemType type, RxList<dynamic> list) {
    final h = hidden;
    if (h.isEmpty) return;
    if (!list.any((s) => h.contains(keyOf(type, s)))) return;
    for (final s in list) {
      final k = keyOf(type, s);
      if (h.contains(k)) hiddenSeen[k] = s;
    }
    list.removeWhere((s) => h.contains(keyOf(type, s)));
  }
}
