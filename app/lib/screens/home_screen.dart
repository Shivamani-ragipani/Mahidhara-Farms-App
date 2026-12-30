import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../config/app_config.dart';
import '../controllers/app_controller.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'product_detail_screen.dart';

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

  void _browseCategory(String category) {
    _controller.category.value = category;
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: motionOf(context, AppMotion.slow), curve: AppMotion.enter);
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
                BrandMark(size: 40),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Mahidhara Farms',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'BricolageGrotesque',
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              if (AppConfig.supportContacts.isNotEmpty) ...[
                CircleIconButton(
                  icon: Icons.chat_rounded,
                  tooltip: 'WhatsApp customer support',
                  iconColor: AppColors.whatsapp,
                  onPressed: () => WhatsAppService.openWhatsAppChat(
                      AppConfig.supportContacts.first.number),
                ),
                const SizedBox(width: 6),
                CircleIconButton(
                  icon: Icons.call_rounded,
                  tooltip: 'Call customer support',
                  iconColor: AppColors.blueDark,
                  onPressed: () => WhatsAppService.callNumber(
                      AppConfig.supportContacts.first.number),
                ),
                const SizedBox(width: 6),
              ],
              CircleIconButton(
                icon: Icons.shopping_bag_outlined,
                tooltip: 'View cart',
                onPressed: () => controller.tabIndex.value = 2,
                badgeChild: const CartBadge(
                  child: Icon(Icons.shopping_bag_outlined,
                      size: 22, color: AppColors.textPrimary),
                ),
              ),
              const SizedBox(width: 6),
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
          const SliverToBoxAdapter(child: _BannerCarousel()),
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
                    AppSpace.page, 0, AppSpace.page, AppSpace.xxl),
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
                    message:
                        'We sell cold-pressed oils, combos, pallilu, karampodi and biyyam. Try a shorter word or clear the filters.',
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
                  AppSpace.page, 0, AppSpace.page, AppSpace.xxl),
              sliver: SliverGrid(
                gridDelegate: _gridDelegate(context, controller),
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final product = products[i];
                    return FadeSlideIn(
                      index: i,
                      child: ProductCard(
                        product: product,
                        onTap: () => Navigator.of(context).push(
                          appRoute(ProductDetailScreen(product: product)),
                        ),
                      ),
                    );
                  },
                  childCount: products.length,
                ),
              ),
            );
          }),
          SliverToBoxAdapter(
            child: Obx(() {
              final showExtras = controller.searchQuery.value.trim().isEmpty &&
                  controller.category.value == 'All';
              if (!controller.loaded.value || !showExtras) {
                return const SizedBox(height: AppSpace.sm);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ComboSpotlight(onSeeCombos: () => _browseCategory('Combos')),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(AppSpace.page, AppSpace.huge,
                        AppSpace.page, AppSpace.md),
                    child: SectionHeader(
                      eyebrow: 'Why Mahidhara',
                      title: 'A farmer company, not a middleman.',
                      subtitle:
                          'Mahidhara Farmers Producer Company Limited (MFPCL), Hyderabad.',
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpace.page),
                    child: _WhyStrip(),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(AppSpace.page, AppSpace.huge,
                        AppSpace.page, AppSpace.md),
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
      BuildContext context, AppController controller) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = productGridColumns(width);
    final ts = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final extent = productCardExtent(
        availableWidth: width, columns: columns, textScale: ts);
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
          AppSpace.page, AppSpace.sm, AppSpace.page, AppSpace.md),
      child: AppSearchField(controller: controller),
    );
  }

  @override
  bool shouldRebuild(_SearchHeaderDelegate old) => false;
}

/// Slideable header banner: 7 product images, swipe left/right,
/// dots below, gentle auto-slide that pauses when touched.
class _BannerCarousel extends StatefulWidget {
  const _BannerCarousel();
  @override
  State<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<_BannerCarousel> {
  final _pages = PageController();
  Timer? _auto;
  int _page = 0;

  static const _banners = [
    (
      'assets/images/oils_combo.jpg',
      'Empowering Farmers',
      'Cold-pressed oils · Delivery FREE',
      'oils_combo'
    ),
    (
      'assets/images/groundnut_oil.jpg',
      'Groundnut Oil',
      'Cold-pressed · Palli Nune',
      'groundnut_oil'
    ),
    (
      'assets/images/sesame_oil.jpg',
      'Sesame Oil',
      'Cold-pressed · Nuvvula Nune',
      'sesame_oil'
    ),
    (
      'assets/images/pallilu.jpg',
      'Pallilu',
      'Raw peanuts from our farmers',
      'pallilu'
    ),
    (
      'assets/images/karampodi.jpg',
      'Karampodi',
      'Red chilli powder, full of flavour',
      'karampodi'
    ),
    (
      'assets/images/turmeric_powder.jpg',
      'Turmeric Powder',
      'From Warangal · Delivery FREE',
      'turmeric_powder'
    ),
    (
      'assets/images/ragi_powder.jpg',
      'Ragi Powder',
      'Healthy ragi flour for the family',
      'ragi_powder'
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startAuto());
  }

  void _startAuto() {
    _auto?.cancel();
    if (!mounted || reducedMotion(context)) return;
    _auto = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_pages.hasClients) return;
      final next = (_page + 1) % _banners.length;
      _pages.animateToPage(next,
          duration: motionOf(context, AppMotion.slow), curve: AppMotion.enter);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final width = MediaQuery.sizeOf(context).width;
    final height = (width * 0.52).clamp(180.0, 240.0);
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Listener(
            onPointerDown: (_) => _auto?.cancel(),
            onPointerUp: (_) => _startAuto(),
            child: PageView.builder(
              controller: _pages,
              itemCount: _banners.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final b = _banners[i];
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpace.page),
                  child: PressScale(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(b.$1, fit: BoxFit.cover, cacheWidth: 900),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0x00000000),
                                  Color(0xB30B2E13),
                                ],
                                stops: [0.45, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            left: AppSpace.lg,
                            right: AppSpace.lg,
                            bottom: AppSpace.lg,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(b.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'BricolageGrotesque',
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    )),
                                const SizedBox(height: 2),
                                Text(b.$3,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFDFF2E2),
                                    )),
                              ],
                            ),
                          ),
                          Positioned(
                            right: AppSpace.md,
                            top: AppSpace.md,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('See product',
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF14532D),
                                      )),
                                  SizedBox(width: 2),
                                  Icon(Icons.arrow_forward_rounded,
                                      size: 15, color: Color(0xFF14532D)),
                                ],
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  final product =
                                      controller.lookupProduct(b.$4);
                                  if (product != null) {
                                    Navigator.of(context).push(appRoute(
                                        ProductDetailScreen(product: product)));
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _banners.length; i++)
              AnimatedContainer(
                duration: motionOf(context, AppMotion.standard),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _page ? AppColors.blue : AppColors.hairlineStrong,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  final AppController controller;
  const _ResultsHeader({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.page, AppSpace.lg, AppSpace.page, AppSpace.md),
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

/// Ink spotlight for the two combo boxes.
class _ComboSpotlight extends StatelessWidget {
  final VoidCallback onSeeCombos;
  const _ComboSpotlight({required this.onSeeCombos});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.page, AppSpace.sm, AppSpace.page, 0),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          boxShadow: AppShadows.raised,
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 126,
                height: 196,
                child: Image.asset('assets/images/oils_combo.jpg',
                    fit: BoxFit.cover, cacheWidth: 320, cacheHeight: 500),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('THE COMBO BOX',
                          style: AppText.overline
                              .copyWith(color: AppColors.skyOnDark)),
                      const SizedBox(height: 6),
                      Text('Three cold-pressed oils, one carton.',
                          style: AppText.subsection.copyWith(
                              fontFamily: 'BricolageGrotesque',
                              color: AppColors.onDark,
                              fontSize: 18,
                              height: 1.15)),
                      const SizedBox(height: 6),
                      Text('Groundnut + sunflower + safflower · 3 × 1 L',
                          style: AppText.caption
                              .copyWith(color: AppColors.onDarkMuted)),
                      const SizedBox(height: 10),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(formatInr(1430),
                              style: AppText.price.copyWith(
                                  color: AppColors.onDark,
                                  fontSize: 19,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ])),
                          Text(formatInr(1860),
                              style: AppText.caption.copyWith(
                                  color: AppColors.textSecondary,
                                  decoration: TextDecoration.lineThrough)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.sky,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: const Text('23% off',
                                style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink)),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.md),
                      SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: onSeeCombos,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.sky,
                            foregroundColor: AppColors.ink,
                            minimumSize: const Size.fromHeight(48),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('See combos'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
        'Our own produce, sold directly.'
      ),
      (
        Icons.water_drop_outlined,
        'Cold-pressed',
        'Oils pressed cold and fine filtered.'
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
                Text(items[i].$3,
                    style: AppText.caption.copyWith(
                        fontSize: 12,
                        height: 1.4,
                        fontWeight: FontWeight.w500)),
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
        'Choose 1 L, 5 L or combo packs and add them to your cart.'
      ),
      (
        'Place your order',
        'Your order is saved and we confirm it. No need to send anything.'
      ),
      (
        'Pay by UPI or cash',
        'Pay in your UPI app and attach the screenshot, or pay cash when it arrives.'
      ),
    ];
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(
                  bottom: i == steps.length - 1 ? 0 : AppSpace.lg),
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
                    child: Text('${i + 1}',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: i == 0 ? AppColors.onDark : AppColors.blueDark,
                        )),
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
          AppSpace.page, AppSpace.huge, AppSpace.page, AppSpace.xxxl),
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
          Text('mahidharafarms.com',
              style: AppText.caption.copyWith(color: AppColors.blueDark)),
          const SizedBox(height: AppSpace.md),
          Text(
            'Biyyam (rice) pack prices are still to be confirmed by the company and are shown as indicative.',
            textAlign: TextAlign.center,
            style: AppText.caption
                .copyWith(fontSize: 11.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
