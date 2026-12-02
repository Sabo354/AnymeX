import 'package:anymex/controllers/offline/offline_storage_controller.dart';
import 'package:anymex/database/isar_models/offline_media.dart';
import 'package:anymex/screens/library/controller/library_controller.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/utils/extension_utils.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'sabo_library_update.dart';
import 'sabo_prefs.dart';

/// The library's own lists as tiles (2×2 cover collage, name, count) —
/// like the category tiles in Sabo's Zangetsu build.
class SaboLibraryTiles extends StatelessWidget {
  const SaboLibraryTiles({super.key, required this.controller});

  final LibraryController controller;

  List<String> _covers(List<String>? ids) {
    if (ids == null || ids.isEmpty) return const [];
    final store = Get.find<OfflineStorageController>();
    final out = <String>[];
    // Newest additions last in the list → show those.
    for (final id in ids.reversed) {
      final OfflineMedia? m = store.getMediaById(id);
      final url = m?.poster ?? m?.cover;
      if (url != null && url.isNotEmpty) out.add(url);
      if (out.length == 4) break;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final lists = controller.customLists.toList();
      final cols = SaboPrefs.tileColumns.value;
      final colors = Theme.of(context).colorScheme;
      final small = cols > 2;
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: small ? 10 : 14,
            crossAxisSpacing: small ? 10 : 14,
            childAspectRatio: 3 / 4,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              final list = lists[i];
              final covers = _covers(list.mediaIds);
              final count = list.mediaIds?.length ?? 0;
              return KeyedSubtree(
                key: ValueKey('sabo-tile-${list.listName}'),
                child: GestureDetector(
                  onTap: () {
                    controller.selectList(i);
                    SaboPrefs.tileOpen.value = true;
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: colors.surfaceContainerHighest),
                        if (covers.isNotEmpty)
                          GridView.count(
                            crossAxisCount: 2,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            childAspectRatio: 3 / 4,
                            children: [
                              for (final c in covers)
                                AnymeXImage(
                                  imageUrl: c,
                                  radius: 0,
                                  memCacheWidth: 240,
                                ),
                            ],
                          ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0xDD000000)],
                              stops: [0.45, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: small ? 8 : 12,
                          right: small ? 8 : 12,
                          bottom: small ? 8 : 12,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                list.listName ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: cols >= 4 ? 11.5 : (small ? 13 : 16),
                                  height: 1.15,
                                ),
                              ),
                              Text(
                                '$count Titel',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: small ? 10.5 : 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
            childCount: lists.length,
          ),
        ),
      );
    });
  }
}

/// Bar above an opened list in tile mode: back to the tiles + list name.
class SaboOpenListBar extends StatelessWidget {
  const SaboOpenListBar({super.key, required this.controller});

  final LibraryController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final i = controller.selectedListIndex.value;
      final names = controller.customListNames;
      final name = i >= 0 && i < names.length ? names[i] : '';
      return Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => SaboPrefs.tileOpen.value = false,
          ),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          if (!controller.type.value.isAnime)
            SaboLibraryUpdate.running.value
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        value: SaboLibraryUpdate.progress.value == 0
                            ? null
                            : SaboLibraryUpdate.progress.value,
                      ),
                    ),
                  )
                : IconButton(
                    tooltip: 'Nach neuen Kapiteln suchen',
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: () => SaboLibraryUpdate.run(
                      controller.processedItems.toList(),
                      label: name,
                    ),
                  ),
        ],
      );
    });
  }
}
