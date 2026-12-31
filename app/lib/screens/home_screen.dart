import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'product_detail_screen.dart';

/// Six hero frames: the company banner plus the five signature products.
const kHomeHeroSlides = <HeroSlide>[
  HeroSlide(
    image: 'assets/images/banner_all.jpg',
    eyebrow: 'EMPOWERING FARMERS',
    title: 'Pure. Natural.\nFarm fresh.',
    subtitle: 'Cold-pressed oils and farm staples, straight from our farmers.',
    ctaKey: 'shop_all',
    fullBleed: true,
  ),
  HeroSlide(
    image: 'assets/images/groundnut_oil.jpg',
    eyebrow: 'COLD-PRESSED',
    title: 'Groundnut Oil',
    subtitle: 'Palli nune, fine filtered. 1 L and 5 L packs.',
    productId: 'groundnut_oil',
  ),
  HeroSlide(
    image: 'assets/images/oils_combo.jpg',
    eyebrow: 'BEST VALUE',
    title: 'Three-Oil\nCombo',
    subtitle: 'Groundnut, sesame and safflower together.',
    productId: 'oils_combo',
  ),
  HeroSlide(
    image: 'assets/images/pallilu.jpg',
    eyebrow: 'FARM FRESH',
    title: 'Pallilu',
    subtitle: 'Raw peanuts from our farmers. 1 kg packs.',
    productId: 'pallilu',
  ),
  HeroSlide(
    image: 'assets/images/turmeric_powder.jpg',
    eyebrow: 'FROM WARANGAL',
    title: 'Turmeric\nPowder',
    subtitle: 'Stone-ground, deep golden colour.',
    productId: 'turmeric_powder',
  ),
  HeroSlide(
    image: 'assets/images/sesame_oil.jpg',
    eyebrow: 'COLD-PRESSED',
    title: 'Sesame Oil',
    subtitle: 'Nuvvula nune for everyday cooking.',
    productId: 'sesame_oil',
  ),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  final _controller = Get.find<AppController>();

  Future<void> _refresh() async {
    await _controller.loadPublished();
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return BrandRefresh(
      onRefresh: _refresh,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.paper,
            foregroundColor: AppColors.textPrimary,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.dark,
            automaticallyImplyLeading: false,
            titleSpacing: AppSpace.page,
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(size: 38),
                SizedBox(width: 9),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mahidhara Farms',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'BricolageGrotesque',
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          height: 1.15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Empowering Farmers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w700,
                          fontSize: 10.5,
                          height: 1.3,
                          letterSpacing: 0.5,
                          color: AppColors.blueDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              // Only the profile icon at the top-right (Varun, 30 Dec).
              CircleIconButton(
                icon: Icons.person_rounded,
                tooltip: 'Profile',
                iconColor: AppColors.blueDark,
                onPressed: () => controller.tabIndex.value = 5,
              ),
              const SizedBox(width: AppSpace.page),
            ],
          ),
          // Search bar stays at the top while scrolling.
          SliverPersistentHeader(
            pinned: true,
            delegate: _SearchHeaderDelegate(controller: controller),
          ),
          SliverToBoxAdapter(
            child: HeroShowcase(
              controller: controller,
              slides: kHomeHeroSlides,
              onSlideTap: (slide) {
                HapticFeedback.selectionClick();
                final id = slide.productId;
                final product = id == null
                    ? null
                    : controller.lookupProduct(id);
                if (product != null) {
                  Navigator.of(context)
                      .push(appRoute(ProductDetailScreen(product: product)));
                } else {
                  controller.tabIndex.value = 1;
                }
              },
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                0,
              ),
              child: DeliveryPromiseBar(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpace.lg),
              child: CategoryRail(controller: controller),
            ),
          ),
          SliverToBoxAdapter(child: _ResultsHeader(controller: controller)),
          Obx(() {
            if (!controller.loaded.value) {
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  0,
                  AppSpace.page,
                  AppSpace.xxl,
                ),
                sliver: SliverGrid(
                  gridDelegate: _gridDelegate(context, controller),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => const ProductCardSkeleton(imageHeight: 170),
                    childCount: 4,
                  ),
                ),
              );
            }
            final products = controller.visibleProducts;
            if (products.isEmpty) {
              return SliverToBoxAdapter(
                child: SizedBox(
                  height: 400,
                  child: EmptyStateView(
                    art: EmptyArt.search,
                    title: 'Nothing on our shelves matches',
                    message: 'We sell cold-pressed oils, combos, pallilu, karampodi and biyyam. Try a shorter word or clear the filters.',
                    actionLabel: 'Clear search & filters',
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
                AppSpace.xxl,
              ),
              sliver: SliverGrid(
                gridDelegate: _gridDelegate(context, controller),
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
          SliverToBoxAdapter(
            child: Obx(() {
              final showExtras =
                  controller.searchQuery.value.trim().isEmpty &&
                  controller.category.value == 'All';
              if (!controller.loaded.value || !showExtras) {
                return const SizedBox(height: AppSpace.sm);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpace.page,
                      AppSpace.huge,
                      AppSpace.page,
                      AppSpace.md,
                    ),
                    child: SectionHeader(
                      eyebrow: 'Why Mahidhara',
                      title: 'A farmer company, not a middleman.',
                      subtitle: 'Mahidhara Farmers Producer Company Limited (MFPCL), Hyderabad.',
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpace.page),
                    child: _WhyStrip(),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpace.page,
                      AppSpace.huge,
                      AppSpace.page,
                      AppSpace.md,
                    ),
                    child: SectionHeader(
                      eyebrow: 'How it works',
                      title: 'From cart to kitchen, in three steps.',
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpace.page),
                    child: _HowItWorks(),
                  ),
                  const _HomeFooter(),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  SliverGridDelegateWithFixedCrossAxisCount _gridDelegate(
    BuildContext context,
    AppController controller,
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

/// Pinned search bar under the app bar (always at the top).
class _SearchHeaderDelegate extends SliverPersistentHeaderDelegate {
  final AppController controller;
  const _SearchHeaderDelegate({required this.controller});
  @override
  double get minExtent => 72;
  @override
  double get maxExtent => 72;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return Container(
      color: AppColors.paper,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.sm,
        AppSpace.page,
        AppSpace.md,
      ),
      child: AppSearchField(controller: controller),
    );
  }

  @override
  bool shouldRebuild(_SearchHeaderDelegate old) => false;
}

class _ResultsHeader extends StatelessWidget {
  final AppController controller;
  const _ResultsHeader({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.lg,
        AppSpace.page,
        AppSpace.md,
      ),
      child: Obx(() {
        final q = controller.searchQuery.value.trim();
        final cat = controller.category.value;
        final count = controller.visibleProducts.length;
        final String title;
        final String subtitle;
        if (q.isNotEmpty) {
          title = 'Search results';
          subtitle =
              '$count ${count == 1 ? 'match' : 'matches'} for “$q”${cat == 'All' ? '' : ' in $cat'}';
        } else if (cat == 'All') {
          title = 'Our products';
          subtitle = '$count natural products · Delivery FREE';
        } else {
          title = cat;
          subtitle = '$count ${count == 1 ? 'product' : 'products'} in $cat';
        }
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
    );
  }
}

class _WhyStrip extends StatelessWidget {
  const _WhyStrip();

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        Icons.diversity_3_outlined,
        'Farmer-owned',
        'Our own produce, sold directly.',
      ),
      (
        Icons.water_drop_outlined,
        'Cold-pressed',
        'Oils pressed cold and fine filtered.',
      ),
      (Icons.payments_outlined, 'UPI or cash', 'Pay by UPI or on delivery.'),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.iceDeep,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(items[i].$1, size: 20, color: AppColors.blueDark),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(items[i].$2, style: AppText.label),
                const SizedBox(height: 3),
                Text(
                  items[i].$3,
                  style: AppText.caption.copyWith(
                    fontSize: 12,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (
        'Pick your packs',
        'Choose 1 L, 5 L or combo packs and add them to your cart.',
      ),
      (
        'Place your order',
        'Your order is saved and we confirm it. No need to send anything.',
      ),
      (
        'Pay by UPI or cash',
        'Pay in your UPI app and attach the screenshot, or pay cash when it arrives.',
      ),
    ];
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == steps.length - 1 ? 0 : AppSpace.lg,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? AppColors.blue : AppColors.iceDeep,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: i == 0 ? AppColors.onDark : AppColors.blueDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(steps[i].$1, style: AppText.label),
                        const SizedBox(height: 2),
                        Text(steps[i].$2, style: AppText.bodyMuted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HomeFooter extends StatelessWidget {
  const _HomeFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.huge,
        AppSpace.page,
        AppSpace.xxxl,
      ),
      child: Column(
        children: [
          const BrandMark(size: 40),
          const SizedBox(height: AppSpace.sm),
          const Text(
            'Mahidhara Farmers Producer Company Limited · Hyderabad',
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
          const SizedBox(height: 2),
          Text(
            'mahidharafarms.com',
            style: AppText.caption.copyWith(color: AppColors.blueDark),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            'Biyyam (rice) pack prices are still to be confirmed by the company and are shown as indicative.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
