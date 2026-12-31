import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'product_detail_screen.dart';

/// Shop tab: search, visual shelf tiles and the filtered catalogue.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _controller = Get.find<AppController>();
  final _scroll = ScrollController();

  static const _shelves = [
    ('Oils', 'assets/images/safflower_oil.jpg'),
    ('Combos', 'assets/images/oils_combo_2.jpg'),
    ('Pallilu', 'assets/images/pallilu.jpg'),
    ('Karampodi', 'assets/images/karampodi.jpg'),
    ('Powders', 'assets/images/turmeric_powder.jpg'),
    ('Flours', 'assets/images/ragi_powder.jpg'),
    ('Grains', 'assets/images/green_grams.jpg'),
    ('Rice', 'assets/images/biyyam_rice.png'),
  ];

  void _select(String category) {
    _controller.category.value = category;
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: motionOf(context, AppMotion.slow),
        curve: AppMotion.enter,
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return SafeArea(
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.xl,
                AppSpace.page,
                0,
              ),
              child: Obx(
                () => SectionHeader(
                  eyebrow: controller.tr('shop'),
                  title: controller.tr('pick_shelf'),
                  subtitle: controller.tr('natural_products'),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.lg,
                AppSpace.page,
                0,
              ),
              child: AppSearchField(
                controller: controller,
                hint: 'Search the shelves…',
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 118,
              child: Obx(() {
                final selected = controller.category.value;
                return ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.lg,
                    AppSpace.page,
                    0,
                  ),
                  children: [
                    _AllTile(
                      selected: selected == 'All',
                      count: controller.products.length,
                      onTap: () => _select('All'),
                    ),
                    for (final shelf in _shelves) ...[
                      const SizedBox(width: AppSpace.md),
                      _ShelfTile(
                        name: shelf.$1,
                        image: shelf.$2,
                        count: controller.products
                            .where((p) => p.category == shelf.$1)
                            .length,
                        selected: selected == shelf.$1,
                        onTap: () => _select(shelf.$1),
                      ),
                    ],
                  ],
                );
              }),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.xl,
                AppSpace.page,
                AppSpace.md,
              ),
              child: Obx(() {
                final q = controller.searchQuery.value.trim();
                final cat = controller.category.value;
                final count = controller.visibleProducts.length;
                final title = q.isNotEmpty
                    ? 'Search results'
                    : cat == 'All'
                    ? 'All products'
                    : cat;
                final subtitle = q.isNotEmpty
                    ? '$count ${count == 1 ? 'match' : 'matches'} for “$q”'
                    : '$count ${count == 1 ? 'product' : 'products'}'
                          '${cat == 'All' ? '' : ' in $cat'}';
                final canClear = q.isNotEmpty || cat != 'All';
                return SectionHeader(
                  title: title,
                  subtitle: subtitle,
                  actionLabel: canClear ? 'Clear' : null,
                  onAction: canClear
                      ? () {
                          controller.searchQuery.value = '';
                          controller.category.value = 'All';
                        }
                      : null,
                );
              }),
            ),
          ),
          Obx(() {
            if (!controller.loaded.value) {
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  0,
                  AppSpace.page,
                  AppSpace.xxxl,
                ),
                sliver: SliverGrid(
                  gridDelegate: _gridDelegate(context),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => const ProductCardSkeleton(imageHeight: 160),
                    childCount: 4,
                  ),
                ),
              );
            }
            final products = controller.visibleProducts;
            if (products.isEmpty) {
              return SliverToBoxAdapter(
                child: SizedBox(
                  height: 360,
                  child: EmptyStateView(
                    art: EmptyArt.search,
                    title: controller.tr('no_match'),
                    message: 'We sell cold-pressed oils, combos, pallilu, karampodi and biyyam. Try another word or browse all products.',
                    actionLabel: 'Show all products',
                    onAction: () {
                      controller.searchQuery.value = '';
                      controller.category.value = 'All';
                    },
                  ),
                ),
              );
            }
            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                0,
                AppSpace.page,
                AppSpace.xxxl,
              ),
              sliver: SliverGrid(
                gridDelegate: _gridDelegate(context),
                delegate: SliverChildBuilderDelegate((context, i) {
                  final cards = expandProductCards(products);
                  final (product, packIndex) = cards[i];
                  return FadeSlideIn(
                    index: i,
                    child: ProductCard(
                      product: product,
                      packIndex: packIndex,
                      onTap: () => Navigator.of(context).push(
                        appRoute(
                          ProductDetailScreen(
                            product: product,
                            initialPackIndex: packIndex,
                          ),
                        ),
                      ),
                    ),
                  );
                }, childCount: expandProductCards(products).length),
              ),
            );
          }),
        ],
      ),
    );
  }

  SliverGridDelegateWithFixedCrossAxisCount _gridDelegate(
    BuildContext context,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = productGridColumns(width);
    final ts = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final extent = productCardExtent(
      availableWidth: width,
      columns: columns,
      textScale: ts,
    );
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: extent,
    );
  }
}

class _AllTile extends StatelessWidget {
  final bool selected;
  final int count;
  final VoidCallback onTap;
  const _AllTile({
    required this.selected,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _TileShell(
      selected: selected,
      onTap: onTap,
      label: 'All products, $count',
      child: Container(
        width: 108,
        color: AppColors.ink,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BrandMark(size: 30, light: true),
            const Spacer(),
            Text(
              Get.find<AppController>().tr('all'),
              style: TextStyle(
                fontFamily: 'BricolageGrotesque',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.onDark,
              ),
            ),
            Text(
              '$count ${Get.find<AppController>().tr('products')}',
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.onDarkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShelfTile extends StatelessWidget {
  final String name;
  final String image;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  const _ShelfTile({
    required this.name,
    required this.image,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _TileShell(
      selected: selected,
      onTap: onTap,
      label: '$name shelf, $count products',
      child: SizedBox(
        width: 148,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              image,
              fit: BoxFit.cover,
              cacheWidth: 320,
              cacheHeight: 260,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x0D07111F), Color(0xD907111F)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'BricolageGrotesque',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onDark,
                    ),
                  ),
                  Text(
                    '$count ${count == 1 ? 'product' : 'products'}',
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onDarkMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Positioned(
                right: AppSpace.sm,
                top: AppSpace.sm,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: AppColors.sky,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AppColors.ink,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TileShell extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final String label;
  final Widget child;
  const _TileShell({
    required this.selected,
    required this.onTap,
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: PressScale(
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: selected ? AppColors.blue : AppColors.hairline,
              width: selected ? 2 : 1,
            ),
            boxShadow: AppShadows.card,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
