import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../data/catalog.dart';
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
            expandedHeight: 248,
            backgroundColor: AppColors.ink,
            foregroundColor: AppColors.onDark,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            automaticallyImplyLeading: false,
            actions: [
              CircleIconButton(
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: 'Chat on WhatsApp',
                onDark: true,
                onPressed: () => showMessageSheet(
                  context,
                  title: 'Chat with us',
                  message: WhatsAppService.buildGeneralMessage(
                      'I have a question about your products.'),
                  whatsappLabel: 'Open WhatsApp',
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              CircleIconButton(
                icon: Icons.shopping_bag_outlined,
                tooltip: 'View cart',
                onDark: true,
                onPressed: () => controller.tabIndex.value = 2,
                badgeChild: const CartBadge(
                  onDark: true,
                  child: Icon(Icons.shopping_bag_outlined,
                      size: 22, color: AppColors.onDark),
                ),
              ),
              const SizedBox(width: AppSpace.lg),
            ],
            flexibleSpace: LayoutBuilder(
              builder: (context, constraints) {
                final top = MediaQuery.paddingOf(context).top;
                final range = 248.0 - kToolbarHeight - top;
                final t = range <= 0
                    ? 1.0
                    : ((constraints.maxHeight - kToolbarHeight - top) / range)
                        .clamp(0.0, 1.0);
                // Hero copy and still-life fade away as the bar collapses,
                // leaving a clean ink toolbar with only the wordmark.
                final contentOpacity = ((t - 0.10) / 0.50).clamp(0.0, 1.0);
                return FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  expandedTitleScale: 1,
                  titlePadding:
                      const EdgeInsets.only(left: AppSpace.lg, bottom: 14),
                  title: const LeafLogo(height: 22, light: true),
                  background: _HeroBackdrop(contentOpacity: contentOpacity),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.page, AppSpace.lg, AppSpace.page, 0),
              child: AppSearchField(controller: controller),
            ),
          ),
          const SliverToBoxAdapter(child: _StoryCarousel()),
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

/// Floating seed particles + layered product shots in the collapsing hero.
class _HeroBackdrop extends StatefulWidget {
  final double contentOpacity;
  const _HeroBackdrop({this.contentOpacity = 1});

  @override
  State<_HeroBackdrop> createState() => _HeroBackdropState();
}

class _HeroBackdropState extends State<_HeroBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 11),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !reducedMotion(context)) _drift.repeat();
    });
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 370;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // The hero is a fixed-height display billboard; clamp its text scaling
    // so large accessibility fonts never collide with the wordmark.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.12,
      child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.paper, AppColors.iceDeep],
        ),
      ),
      child: Opacity(
        opacity: widget.contentOpacity,
        child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _drift,
              builder: (context, _) => CustomPaint(
                painter: _SeedDriftPainter(
                  t: reducedMotion(context) ? 0 : _drift.value,
                ),
              ),
            ),
          ),
          Positioned(
            left: AppSpace.page,
            top: compact ? 62 : 68,
            right: compact ? 108 : 136,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FARMER-OWNED · HYDERABAD',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.overline.copyWith(color: AppColors.blue)),
                const SizedBox(height: 6),
                Text(
                  'Empowering\nFarmers.',
                  style: AppText.displayHero.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: compact ? 23 : 27,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'For Global Health — cold-pressed oils and farm staples, seed to plate.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontFamilyFallback: const ['NotoSansTelugu'],
                    color: AppColors.textSecondary,
                    fontSize: compact ? 11.5 : 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          // Product still-life: one large bottle, one small combo card.
          Positioned(
            right: compact ? 2 : 8,
            top: compact ? 72 : 60,
            child: SizedBox(
              width: compact ? 100 : 118,
              height: compact ? 132 : 148,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Transform.rotate(
                      angle: 0.035,
                      child: Container(
                        width: compact ? 88 : 104,
                        height: compact ? 118 : 136,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: AppColors.hairlineOnDark, width: 1),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x66000000),
                                blurRadius: 22,
                                offset: Offset(0, 12)),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/images/groundnut_oil.jpg',
                          fit: BoxFit.cover,
                          cacheWidth: (160 * dpr).round(),
                          cacheHeight: (220 * dpr).round(),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      width: compact ? 40 : 46,
                      height: compact ? 40 : 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.ink, width: 2.5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/oils_combo.jpg',
                        fit: BoxFit.cover,
                        cacheWidth: (96 * dpr).round(),
                        cacheHeight: (96 * dpr).round(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Bottom fade keeps the wordmark legible over the still-life.
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 58,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x0007111F), Color(0xCC07111F)],
                ),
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

/// Slow drifting seeds behind the hero headline (subtle, same-palette).
class _SeedDriftPainter extends CustomPainter {
  final double t;
  const _SeedDriftPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    const seeds = [
      (0.08, 0.74, 1.0, 0.2),
      (0.24, 0.40, 0.7, 1.7),
      (0.42, 0.84, 0.9, 3.1),
      (0.58, 0.32, 0.6, 4.2),
      (0.71, 0.66, 1.1, 2.4),
      (0.86, 0.46, 0.8, 5.3),
      (0.93, 0.80, 0.6, 0.9),
      (0.33, 0.22, 0.5, 3.7),
    ];
    for (final s in seeds) {
      final phase = (t + s.$4 / 6.28) % 1.0;
      final y = (s.$2 - phase * 0.16) * size.height;
      final x = (s.$1 + math.sin((t + s.$4) * 2 * math.pi) * 0.012) * size.width;
      final r = s.$3 * 2.4;
      final opacity = (0.20 + 0.18 * math.sin(phase * math.pi)).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = AppColors.sky.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(phase * math.pi + s.$4);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * 1.1, height: r * 2), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SeedDriftPainter old) => old.t != t;
}

/// Three honest story cards built from the product range itself.
class _StoryCarousel extends StatefulWidget {
  const _StoryCarousel();

  @override
  State<_StoryCarousel> createState() => _StoryCarouselState();
}

class _StoryCarouselState extends State<_StoryCarousel> {
  final _pages = PageController(viewportFraction: 0.9);
  Timer? _auto;
  Timer? _resume;
  int _page = 0;

  static const _stories = [
    (
      'COLD-PRESSED OILS',
      'The everyday oil,\ncold-pressed.',
      'Groundnut, safflower, sesame & sunflower — 1 L from ₹400.',
      'assets/images/groundnut_oil.jpg',
      'Oils',
      'Groundnut Oil'
    ),
    (
      'OILS COMBO',
      'Three oils.\nOne kitchen.',
      'Groundnut + sunflower + safflower · 3 × 1 L — ₹1,430.',
      'assets/images/oils_combo.jpg',
      'Combos',
      'Oils Combo'
    ),
    (
      'FROM THE FARM',
      'Pallilu, karampodi,\nbiyyam.',
      'Raw peanuts, chilli powder and rice for everyday meals.',
      'assets/images/pallilu.jpg',
      'Pallilu',
      'Pallilu'
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    _auto?.cancel();
    if (!mounted || reducedMotion(context)) return;
    _auto = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_pages.hasClients) return;
      final next = (_page + 1) % _stories.length;
      _pages.animateToPage(next,
          duration: motionOf(context, AppMotion.slow), curve: AppMotion.enter);
    });
  }

  void _pause() {
    _auto?.cancel();
    _resume?.cancel();
    _resume = Timer(const Duration(seconds: 6), _start);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _resume?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final ts = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final cardHeight = 132 + 58 * (ts - 1);
    return Column(
      children: [
        const SizedBox(height: AppSpace.md),
        SizedBox(
          height: cardHeight,
          child: Listener(
            onPointerDown: (_) => _pause(),
            child: PageView.builder(
              controller: _pages,
              itemCount: _stories.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final s = _stories[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: PressScale(
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(AppSpace.md),
                      radius: AppRadius.lg,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        controller.category.value = s.$5;
                        final product = productById(s.$6);
                        if (product != null) {
                          Navigator.of(context).push(
                              appRoute(ProductDetailScreen(product: product)));
                        }
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(s.$1,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.overline
                                        .copyWith(color: AppColors.blueDark)),
                                const SizedBox(height: 4),
                                Text(s.$2,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.subsection.copyWith(
                                        fontFamily: 'BricolageGrotesque',
                                        fontSize: 17,
                                        height: 1.12)),
                                const SizedBox(height: 5),
                                Text(s.$3,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.caption.copyWith(
                                        fontSize: 11.5, height: 1.35)),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: Image.asset(s.$4,
                                width: 96,
                                height: 106,
                                fit: BoxFit.cover,
                                cacheWidth: 240,
                                cacheHeight: 260),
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
            for (var i = 0; i < _stories.length; i++)
              Semantics(
                label: 'Story ${i + 1} of ${_stories.length}',
                selected: _page == i,
                child: AnimatedContainer(
                  duration: motionOf(context, AppMotion.standard),
                  curve: AppMotion.curve,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _page == i ? 24 : 8,
                  height: 3,
                  decoration: BoxDecoration(
                    color: _page == i ? AppColors.blue : AppColors.hairlineStrong,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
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
          subtitle = '$count products · cold-pressed oils & farm staples';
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
                            borderRadius: BorderRadius.circular(AppRadius.pill),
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
      (
        Icons.payments_outlined,
        'UPI or cash',
        'Pay by UPI or on delivery.'
      ),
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
                        fontSize: 12, height: 1.4, fontWeight: FontWeight.w500)),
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
        'Send the order on WhatsApp',
        'WhatsApp opens with your order filled in. Tap Send there so we receive it.'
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
            style: AppText.caption.copyWith(
                fontSize: 11.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
