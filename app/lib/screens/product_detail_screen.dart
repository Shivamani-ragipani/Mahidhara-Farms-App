import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final int initialPackIndex;
  const ProductDetailScreen({
    super.key,
    required this.product,
    this.initialPackIndex = 0,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late int _packIndex = widget.initialPackIndex;
  int _qty = 1;
  final _scroll = ScrollController();
  bool _showTitle = false;

  Product get _product => widget.product;
  PackOption get _pack => _product.packs[_packIndex];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final offset = _scroll.offset;
    if (!_showTitle && offset > 300) {
      setState(() => _showTitle = true);
    } else if (_showTitle && offset < 270) {
      setState(() => _showTitle = false);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  /// "₹40 / 100 ml" clarity derived from the pack label (display only).
  String? _perUnit(PackOption pack) {
    final m = RegExp(
      r'^([\d.]+)\s*(ml|l|g|kg)$',
      caseSensitive: false,
    ).firstMatch(pack.label.trim());
    if (m == null) return null;
    final value = double.tryParse(m.group(1)!);
    if (value == null || value == 0) return null;
    final unit = m.group(2)!.toLowerCase();
    final base = switch (unit) {
      'l' => value * 1000,
      'kg' => value * 1000,
      _ => value,
    };
    final per100 = pack.price / base * 100;
    final label = (unit == 'ml' || unit == 'l') ? '100 ml' : '100 g';
    return '${formatInr(per100.round())} / $label';
  }

  void _addToCart(AppController controller) {
    HapticFeedback.mediumImpact();
    controller.addToCart(_product, _pack, qty: _qty);
    setState(() => _qty = 1);
    showAppSnack(
      context,
      'Added ${_product.name} (${_pack.label}) to cart',
      actionLabel: 'View cart',
      onAction: () => _openCart(controller),
    );
  }

  void _openCart(AppController controller) {
    controller.tabIndex.value = 2;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final product = _product;
    final pack = _pack;
    final pending = product.pricePending;
    final related = controller.products
        .where((p) => p.id != product.id && p.category != product.category)
        .take(4)
        .toList();
    final relatedList = related.isEmpty
        ? controller.products.where((p) => p.id != product.id).take(4).toList()
        : related;

    return Scaffold(
      backgroundColor: AppColors.ice,
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 392,
            backgroundColor: AppColors.ice,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.dark,
            leadingWidth: 56,
            leading: const Center(child: AppBackButton()),
            title: AnimatedOpacity(
              opacity: _showTitle ? 1 : 0,
              duration: motionOf(context, AppMotion.quick),
              child: Obx(
                () => Text(
                  controller.productName(product),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title.copyWith(fontSize: 18),
                ),
              ),
            ),
            actions: [
              Center(
                child: CircleIconButton(
                  icon: Icons.shopping_bag_outlined,
                  tooltip: 'View cart',
                  onPressed: () => _openCart(controller),
                  badgeChild: const CartBadge(
                    child: Icon(
                      Icons.shopping_bag_outlined,
                      size: 22,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Center(child: TranslateButton()),
              const SizedBox(width: AppSpace.lg),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: _DetailHero(product: product, pack: pack),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.xl,
                AppSpace.page,
                AppSpace.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(
                    () => Text(
                      controller.productName(product),
                      style: AppText.display,
                    ),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(product.localName, style: AppText.bodyMuted),
                  const SizedBox(height: AppSpace.lg),
                  _PriceBlock(
                    product: product,
                    pack: pack,
                    perUnit: _perUnit(pack),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  const Text('Pack size', style: AppText.label),
                  const SizedBox(height: AppSpace.sm),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: [
                      for (var i = 0; i < product.packs.length; i++)
                        _PackCard(
                          pack: product.packs[i],
                          perUnit: _perUnit(product.packs[i]),
                          selected: i == _packIndex,
                          pending: pending,
                          onTap: () => setState(() => _packIndex = i),
                        ),
                    ],
                  ),
                  if (pending) ...[
                    const SizedBox(height: AppSpace.md),
                    const NoteBanner(
                      icon: Icons.info_outline_rounded,
                      title: 'Price to confirm',
                      body: 'Biyyam (rice) pack prices are still indicative and will be confirmed by the company. The amount shown is not final.',
                      tone: NoteTone.warning,
                    ),
                  ],
                  if (!product.available) ...[
                    const SizedBox(height: AppSpace.md),
                    NoteBanner(
                      icon: Icons.block_rounded,
                      title: controller.tr('not_available'),
                      body: 'Biyyam (Rice) is not available right now. Please choose another product.',
                      tone: NoteTone.warning,
                    ),
                  ],
                  const SizedBox(height: AppSpace.xl),
                  Obx(
                    () => AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: Text(
                        controller.productDesc(product),
                        key: ValueKey(controller.language.value),
                        style: AppText.body,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xxl),
                  InfoTile(
                    icon: Icons.restaurant_outlined,
                    title: controller.tr('how_to_use'),
                    body: product.usage,
                  ),
                  InfoTile(
                    icon: Icons.inventory_2_outlined,
                    title: controller.tr('storage'),
                    body: product.storage,
                  ),
                  const InfoTile(
                    icon: Icons.local_shipping_outlined,
                    title: 'Delivery & payment',
                    body: 'FREE delivery. Pay by UPI or Cash on Delivery.',
                  ),
                  const SizedBox(height: AppSpace.lg),
                  const SectionHeader(
                    eyebrow: 'Goes well with',
                    title: 'You may also like',
                  ),
                  const SizedBox(height: AppSpace.md),
                  SizedBox(
                    height:
                        172 +
                        94 +
                        60 *
                            MediaQuery.textScalerOf(context)
                                .scale(1)
                                .clamp(1.0, 1.5),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      itemCount: relatedList.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpace.md),
                      itemBuilder: (context, i) => SizedBox(
                        width: 172,
                        child: ProductCard(
                          product: relatedList[i],
                          onTap: () => Navigator.of(context).push(
                            appRoute(
                              ProductDetailScreen(product: relatedList[i]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.md,
            AppSpace.page,
            AppSpace.md,
          ),
          decoration: const BoxDecoration(
            color: AppColors.paper,
            border: Border(top: BorderSide(color: AppColors.hairline)),
            boxShadow: AppShadows.bar,
          ),
          child: Obx(() {
            final item = controller.cartItemFor(product.id, pack.label);
            final shownQty = item?.qty ?? _qty;
            return Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AnimatedSwitcher(
                          duration: motionOf(context, AppMotion.quick),
                          child: Text(
                            formatInr(pack.price * shownQty),
                            key: ValueKey('${pack.label}-$shownQty'),
                            style: AppText.priceLarge.copyWith(fontSize: 22),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item == null
                            ? '${pack.label} · ${formatInr(pack.price)} each'
                            : 'In cart · ${item.qty} × ${pack.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  flex: 7,
                  child: SizedBox(
                    height: 52,
                    child: AnimatedSwitcher(
                      duration: motionOf(context, AppMotion.standard),
                      switchInCurve: AppMotion.enter,
                      switchOutCurve: AppMotion.exit,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween(
                            begin: 0.96,
                            end: 1.0,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: !product.available
                          ? FilledButton(
                              key: const ValueKey('not-available'),
                              onPressed: null,
                              style: FilledButton.styleFrom(
                                disabledBackgroundColor: const Color(
                                  0xFFB0BEC5,
                                ),
                                disabledForegroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                              ),
                              child: Obx(
                                () => Text(
                                  controller.tr('not_available'),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            )
                          : item == null
                          ? FilledButton(
                              key: const ValueKey('add-to-cart'),
                              onPressed: () => _addToCart(controller),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.add_shopping_cart_rounded,
                                      size: 19,
                                    ),
                                    SizedBox(width: 8),
                                    Obx(
                                      () => Text(controller.tr('add_to_cart')),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : QtyStepper(
                              key: const ValueKey('in-cart-stepper'),
                              expand: true,
                              filled: true,
                              qty: item.qty,
                              onChanged: (q) => controller.setQty(item, q),
                            ),
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _DetailHero extends StatelessWidget {
  final Product product;
  final PackOption pack;
  const _DetailHero({required this.product, required this.pack});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.ice,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        60,
        AppSpace.page,
        AppSpace.md,
      ),
      child: Tilt3D(
        maxTiltDegrees: 8,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: AppColors.hairline),
            boxShadow: AppShadows.hero,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: ProductImage(
                  key: ValueKey(pack.image ?? product.image),
                  product: product,
                  imageOverride: pack.image,
                  heroTag: 'product-${product.id}-${pack.label}',
                  fit: BoxFit.cover,
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000B3D1E), Color(0x1F0B3D1E)],
                    stops: [0.62, 1.0],
                  ),
                ),
              ),
              Positioned(
                left: AppSpace.md,
                top: AppSpace.md,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    product.category.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      color: AppColors.onDark,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                    ),
                  ),
                ),
              ),
              if (product.pricePending)
                const Positioned(
                  right: AppSpace.md,
                  top: AppSpace.md,
                  child: PricePendingBadge(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceBlock extends StatelessWidget {
  final Product product;
  final PackOption pack;
  final String? perUnit;
  const _PriceBlock({
    required this.product,
    required this.pack,
    required this.perUnit,
  });

  @override
  Widget build(BuildContext context) {
    final pending = product.pricePending;
    final mrp = pack.mrp;
    final discount = pending ? null : pack.discountPercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(formatInr(pack.price), style: AppText.priceLarge),
            if (mrp != null && !pending) ...[
              const SizedBox(width: AppSpace.sm),
              Text(
                formatInr(mrp),
                style: AppText.bodyMuted.copyWith(
                  decoration: TextDecoration.lineThrough,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
            if (discount != null) ...[
              const SizedBox(width: AppSpace.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.sky,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '$discount% off',
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          pending
              ? 'Indicative price · to be confirmed by the company'
              : mrp != null && mrp > pack.price
              ? 'MRP ${formatInr(mrp)} · You save ${formatInr(mrp - pack.price)}${perUnit != null ? ' · $perUnit' : ''}'
              : (perUnit ?? 'Inclusive of all taxes'),
          style: AppText.caption.copyWith(
            color: pending ? AppColors.warning : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _PackCard extends StatelessWidget {
  final PackOption pack;
  final String? perUnit;
  final bool selected;
  final bool pending;
  final VoidCallback onTap;
  const _PackCard({
    required this.pack,
    required this.perUnit,
    required this.selected,
    required this.pending,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label:
          'Pack ${pack.label}, ${formatInr(pack.price)}${pending ? ', price to confirm' : ''}',
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AnimatedContainer(
          duration: motionOf(context, AppMotion.standard),
          curve: AppMotion.curve,
          constraints: const BoxConstraints(minWidth: 104, minHeight: 64),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.iceDeep : AppColors.paper,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? AppColors.blue : AppColors.hairlineStrong,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: AppColors.blue,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    pack.label,
                    style: AppText.label.copyWith(
                      fontSize: 15,
                      color: selected
                          ? AppColors.blueDeep
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatInr(pack.price),
                    style: AppText.price.copyWith(fontSize: 14.5),
                  ),
                  if (pack.mrp != null && !pending) ...[
                    const SizedBox(width: 5),
                    Text(
                      formatInr(pack.mrp!),
                      style: AppText.caption.copyWith(
                        fontSize: 11.5,
                        decoration: TextDecoration.lineThrough,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                pending ? 'Indicative' : (perUnit ?? ''),
                style: AppText.caption.copyWith(
                  fontSize: 11.5,
                  color: pending ? AppColors.warning : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
