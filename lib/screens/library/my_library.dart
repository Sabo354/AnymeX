import 'package:anymex/l10n/l10n_extension.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:anymex/controllers/offline/offline_storage_controller.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';

import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/database/isar_models/offline_media.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/anime/details_page.dart';
import 'package:anymex/screens/library/controller/library_controller.dart';
import 'package:anymex/screens/library/widgets/history_model.dart';
import 'package:anymex/screens/library/widgets/library_deps.dart';
// import 'package:anymex/screens/library/widgets/library_header.dart';
import 'package:anymex/screens/manga/details_page.dart';
import 'package:anymex/screens/novel/details/details_view.dart';
import 'package:anymex/screens/settings/widgets/history_card_gate.dart';
import 'package:anymex/screens/settings/widgets/history_card_selector.dart';
import 'package:anymex/utils/extension_utils.dart';
import 'package:anymex/utils/function.dart';

import 'package:anymex/widgets/common/cards/card_gate.dart';
import 'package:anymex/widgets/exceptions/empty_library.dart';
import 'package:anymex/widgets/helper/platform_builder.dart';
import 'package:anymex/widgets/helper/tv_wrapper.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:anymex/widgets/common/scroll_aware_app_bar.dart';
import 'package:anymex/widgets/header/header.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter/services.dart';
import 'package:anymex/controllers/media_mode_controller.dart';
import 'package:anymex/sabo/library_tiles.dart';
import 'package:anymex/sabo/sabo_prefs.dart';
import 'package:anymex/sabo/sabo_chapters.dart';
import 'package:anymex/sabo/sabo_library_update.dart';

class MyLibrary extends StatefulWidget {
  final ItemType? type;
  const MyLibrary({super.key, this.type});

  @override
  State<MyLibrary> createState() => _MyLibraryState();
}

class _MyLibraryState extends State<MyLibrary>
    with AutomaticKeepAliveClientMixin {
  late final ScrollController _scrollController;
  final ValueNotifier<bool> _isAppBarVisibleExternally =
      ValueNotifier<bool>(true);
  late Worker _mediaModeWorker;

  @override
  bool get wantKeepAlive => true;

  Future<void> _saboRefresh() async {
    final controller = Get.find<LibraryController>();
    if (controller.type.value.isAnime) {
      snackBar('Aktualisieren gibt es für Mangas');
      return;
    }
    final store = Get.find<OfflineStorageController>();
    final overview = SaboPrefs.tiles.value && !SaboPrefs.tileOpen.value;
    if (overview || controller.selectedListIndex.value < 0) {
      final ids = <String>{};
      for (final l in controller.customLists) {
        ids.addAll(l.mediaIds ?? const []);
      }
      final items = [
        for (final id in ids)
          if (store.getMangaById(id) case final m?) m,
      ];
      await SaboLibraryUpdate.run(items);
    } else {
      final i = controller.selectedListIndex.value;
      final names = controller.customListNames;
      await SaboLibraryUpdate.run(
        controller.processedItems.toList(),
        label: i < names.length ? names[i] : null,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    SaboPrefs.ensureLoaded();
    final mediaModeController = Get.put(MediaModeController());
    final libraryController = Get.put(LibraryController());

    libraryController.switchCategory(mediaModeController.mode);
    _mediaModeWorker = ever(mediaModeController.rxMode, (ItemType type) {
      SaboPrefs.tileOpen.value = false;
      libraryController.switchCategory(type);
    });
  }

  @override
  void didUpdateWidget(MyLibrary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.type != null && widget.type != oldWidget.type) {
      Get.find<LibraryController>().switchCategory(widget.type!);
    }
  }

  @override
  void dispose() {
    _mediaModeWorker.dispose();
    _scrollController.dispose();
    _isAppBarVisibleExternally.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = Get.find<LibraryController>();
    final isDesktop = MediaQuery.sizeOf(context).width > 600;
    final statusBarHeight = MediaQuery.paddingOf(context).top;
    const appBarHeight = kToolbarHeight + 20;
    final settings = Get.find<Settings>();

    return Obx(() {
      final isLegacy = settings.useLegacyNavbar;
      final double extraHeight = isDesktop
          ? 100.0
          : (isLegacy ? 96.0 : 60.0);
      final double topOffset = statusBarHeight + appBarHeight + extraHeight;

      final saboTiles = SaboPrefs.tiles.value;
      final saboOpen = SaboPrefs.tileOpen.value;
      return PopScope(
        // Tile mode: back closes the opened list first.
        canPop: !(saboTiles && saboOpen),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) SaboPrefs.tileOpen.value = false;
        },
        child: Scaffold(
        extendBodyBehindAppBar: true,
        body: Stack(
          children: [
            RefreshIndicator(
              // Sabo: pull down = look for new chapters (this list, or the
              // whole library on the tile overview).
              edgeOffset: topOffset,
              notificationPredicate: (n) =>
                  n.depth == 0 && n.metrics.axis == Axis.vertical,
              onRefresh: () async {
                unawaited(_saboRefresh());
              },
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: topOffset,
                    ),
                  ),
                  _LibraryContent(controller: controller),
                ],
              ),
            ),
            CustomAnimatedAppBar(
              isVisible: _isAppBarVisibleExternally,
              scrollController: _scrollController,
              headerContent: Obx(
                () => Header(
                  title: context.l10n.libraryLabel,
                  subtitle: context.l10n.allYourLocalShi,
                  isSearchActive: controller.isSearchActive.value,
                  searchBar: HeaderSearchBar(
                    controller: controller.searchController,
                    onChanged: controller.search,
                    onClose: controller.toggleSearch,
                    hintText: context.l10n.searchInLibrary,
                  ),
                  actions: [
                    HeaderActionButton(
                      icon: IconlyLight.search,
                      onTap: controller.toggleSearch,
                    ),
                    2.width(),
                    HeaderActionButton(
                      icon: Icons.sort_rounded,
                      onTap: () => showLibrarySortSheet(context, controller),
                    ),
                  ],
                  bottom: () {
                    // Sabo: tile mode replaces the list chips with tiles
                    // (overview) or a back bar (list open).
                    final Widget tabs = !SaboPrefs.tiles.value ||
                            controller.isSearchActive.value
                        ? ChipTabs(controller: controller)
                        : SaboPrefs.tileOpen.value
                            ? SaboOpenListBar(controller: controller)
                            : const SizedBox(height: 4);
                    return isLegacy
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LibrarySegmentedControl(controller: controller),
                              const SizedBox(height: 2),
                              tabs,
                            ],
                          )
                        : tabs;
                  }(),
                ),
              ),
              visibleStatusBarStyle: SystemUiOverlayStyle(
                statusBarIconBrightness:
                    Theme.of(context).brightness == Brightness.light
                        ? Brightness.dark
                        : Brightness.light,
                statusBarBrightness: Theme.of(context).brightness,
                statusBarColor: Colors.transparent,
              ),
              hiddenStatusBarStyle: SystemUiOverlayStyle(
                statusBarIconBrightness:
                    Theme.of(context).brightness == Brightness.light
                        ? Brightness.light
                        : Brightness.dark,
                statusBarBrightness:
                    Theme.of(context).brightness == Brightness.light
                        ? Brightness.dark
                        : Brightness.light,
                statusBarColor: Colors.transparent,
              ),
            ),
          ],
        ),
      ),
      );
    });
  }
}

class _LibraryContent extends StatelessWidget {
  final LibraryController controller;

  const _LibraryContent({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value && controller.rawItems.isEmpty) {
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      }

      // Sabo: tile overview of the lists.
      if (SaboPrefs.tiles.value &&
          !SaboPrefs.tileOpen.value &&
          !controller.isSearchActive.value &&
          controller.customLists.isNotEmpty) {
        return SaboLibraryTiles(controller: controller);
      }
      final data = controller.processedItems;
      if (data.isEmpty) {
        return const SliverToBoxAdapter(child: EmptyLibrary());
      }

      if (controller.selectedListIndex.value == -1) {
        return _buildHistoryView(context, data);
      } else {
        return _buildGridView(context, data);
      }
    });
  }

  Widget _buildHistoryView(BuildContext context, List<OfflineMedia> data) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(10, 20, 10, 130),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: getResponsiveCrossAxisVal(
            MediaQuery.sizeOf(context).width - 120,
            itemWidth: 400,
          ),
          crossAxisSpacing: 10,
          mainAxisSpacing: 0,
          mainAxisExtent: getHistoryCardHeight(
            HistoryCardStyle.values[settingsController.historyCardStyle],
            context,
          ),
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            final historyModel = HistoryModel.fromOfflineMedia(
              data[i],
              controller.type.value,
            );
            return HistoryCardGate(
              data: historyModel,
              cardStyle:
                  HistoryCardStyle.values[settingsController.historyCardStyle],
            );
          },
          childCount: data.length,
        ),
      ),
    );
  }

  Widget _buildGridView(BuildContext context, List<OfflineMedia> items) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
      sliver: SliverGrid(
        gridDelegate: _getSliverDelegate(context),
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            OfflineMedia item = items[i];
            final tag =
                '${item.mediaId ?? item.id}-library-grid-${controller.type.value.name}';
            return AnymexOnTap(
              margin: 0,
              scale: 1,
              onTap: () => _handleItemTap(context, item, items, i, tag),
              child: _saboUnreadBadge(
                context,
                item,
                MediaCardGate(
                  itemData: items[i],
                  tag: tag,
                  variant: DataVariant.library,
                  type: controller.type.value,
                ),
              ),
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }

  /// Sabo: Mihon-style number of unread chapters on manga / novel covers.
  Widget _saboUnreadBadge(
      BuildContext context, OfflineMedia item, Widget card) {
    if (controller.type.value.isAnime) return card;
    final n = saboUnreadCount(item);
    if (n == null || n <= 0) return card;
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        card,
        Positioned(
          top: 6,
          left: 6,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                n > 999 ? '999+' : '$n',
                style: TextStyle(
                  color: colors.onPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  SliverGridDelegateWithFixedCrossAxisCount _getSliverDelegate(
      BuildContext context) {
    if (controller.gridCount.value == 0) {
      const horizontalPadding = 32.0;
      const crossAxisSpacing = 10.0;
      final availableWidth =
          MediaQuery.sizeOf(context).width - horizontalPadding;
      final isDesktop = getPlatform(context);
      final itemWidth = isDesktop ? 170.0 : 140.0;

      final crossAxisCount = math.max(
        1,
        ((availableWidth + crossAxisSpacing) / (itemWidth + crossAxisSpacing))
            .floor(),
      );

      return SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: crossAxisSpacing,
        mainAxisSpacing: 20,
        childAspectRatio: getGridCardAspectRatio(
          context: context,
          crossAxisCount: crossAxisCount,
          spacing: crossAxisSpacing,
          padding: horizontalPadding,
        ),
      );
    }

    final crossCount = math.max(1, controller.gridCount.value);
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossCount,
      crossAxisSpacing: 0,
      mainAxisSpacing: 10,
      childAspectRatio: getGridCardAspectRatio(
        context: context,
        crossAxisCount: crossCount,
        spacing: 0,
        padding: 32.0,
      ),
    );
  }

  void _handleItemTap(BuildContext context, OfflineMedia item,
      List<OfflineMedia> items, int index, String tag) {
    if (controller.type.value.isAnime) {
      navigateWithAnimation(() => AnimeDetailsPage(
          media: Media.fromOfflineMedia(item, ItemType.anime), tag: tag));
    } else if (controller.type.value.isManga) {
      navigateWithAnimation(() => MangaDetailsPage(
          media: Media.fromOfflineMedia(item, ItemType.manga), tag: tag));
    } else {
      final sourceName = item.season ?? '';
      final source = sourceName.isNotEmpty
          ? sourceController.getNovelExtensionByName(sourceName)
          : null;

      navigateWithAnimation(() => NovelDetailsPage(
          source: source,
          media: Media.fromOfflineMedia(items[index], ItemType.novel),
          tag: tag));
    }
  }
}
