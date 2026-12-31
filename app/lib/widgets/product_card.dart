import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import 'motion.dart';
import 'qty_stepper.dart';

/// Product photo decoded at display size, with a short fade-in and a
/// reserved frame so nothing jumps while it decodes.
class ProductImage extends StatelessWidget {
  final Product product;
  final BoxFit fit;
  final bool hero;
  final double? cacheWidth;
  final String? imageOverride;
  final String? heroTag;
  const ProductImage({
    super.key,
    required this.product,
    this.imageOverride,
    this.heroTag,
    this.fit = BoxFit.cover,
    this.hero = true,
    this.cacheWidth,
  });

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final Widget image = LayoutBuilder(
      builder: (context, constraints) {
        int? width = cacheWidth?.round();
        if (width == null && constraints.hasBoundedWidth) {
          width = (constraints.maxWidth * dpr).clamp(120, 1400).round();
        }
        return Image.asset(
          imageOverride ?? product.image,
          fit: fit,
          cacheWidth: width,
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, wasSync) {
            if (wasSync || reducedMotion(context)) return child;
            return AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              child: child,
            );
          },
          errorBuilder: (context, error, stack) => ColoredBox(
            color: AppColors.iceDeep,
            child: Center(
              child: Icon(
                Icons.image_not_supported_outlined,
                color: AppColors.blueDark.withValues(alpha: 0.5),
                size: 32,
              ),
            ),
          ),
        );
      },
    );
    if (!hero) return image;
    return Hero(tag: heroTag ?? 'product-${product.id}', child: image);
  }
}

/// Small amber pill that keeps Biyyam honest: the price is a placeholder.
class PricePendingBadge extends StatelessWidget {
  final bool compact;
  const PricePendingBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.warningSurface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.warningBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: compact ? 12 : 13,
            color: AppColors.warning,
          ),
          const SizedBox(width: 3),
          Text(
            'Price to confirm',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontFamilyFallback: const ['NotoSansTelugu'],
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              height: 1.15,
              color: AppColors.warning,
            ),
          ),
        ],
      ),
    );
  }
}

/// Catalogue card: photo-first, quiet chrome, one clear action.
/// Expands multi-pack oils into separate cards (1 L card, 5 L card),
/// each with its own photo and price. Other products stay one card.
List<(Product, int)> expandProductCards(List<Product> products) {
  final out = <(Product, int)>[];
  for (final p in products) {
    if (p.category == 'Oils' && p.packs.length > 1) {
      for (var i = 0; i < p.packs.length; i++) {
        out.add((p, i));
      }
    } else {
      out.add((p, 0));
    }
  }
  return out;
}

class ProductCard extends StatefulWidget {
  final Product product;
  final VoidCallback onTap;
  final int packIndex;
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.packIndex = 0,
  });

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final product = widget.product;
    final pack =
        product.packs[widget.packIndex.clamp(0, product.packs.length - 1)];
    final pending = product.pricePending;
    final discount = pending ? null : pack.discountPercent;
    final subtitle = _cardSubtitle(product);

    return Semantics(
      button: true,
      label:
          '${product.name}, $subtitle, ${formatInr(pack.price)}${pending ? ', price to confirm' : ''}. Open product details',
      child: PressScale(
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
            boxShadow: AppShadows.card,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 1.0,
                        child: ProductImage(
                          product: product,
                          imageOverride: pack.image,
                          heroTag: 'product-${product.id}-${pack.label}',
                        ),
                      ),
                      Positioned(
                        left: AppSpace.sm,
                        top: AppSpace.sm,
                        child: pending
                            ? const PricePendingBadge()
                            : discount != null
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.sky,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  '$discount% off',
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    color: AppColors.ink,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.md,
                        AppSpace.md,
                        AppSpace.md,
                        AppSpace.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Obx(
                            () => Text(
                              product.category == 'Oils' &&
                                      product.packs.length > 1
                                  ? '${controller.productName(product)} ${pack.label}'
                                  : controller.productName(product),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.cardTitle,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption,
                          ),
                          const Spacer(),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    formatInr(pack.price),
                                    maxLines: 1,
                                    softWrap: false,
                                    style: AppText.price,
                                  ),
                                ),
                              ),
                              if (pack.mrp != null && !pending) ...[
                                const SizedBox(width: 5),
                                Text(
                                  formatInr(pack.mrp!),
                                  maxLines: 1,
                                  style: AppText.caption.copyWith(
                                    decoration: TextDecoration.lineThrough,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  pending ? 'indicative' : '/ ${pack.label}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(
                                    color: pending
                                        ? AppColors.warning
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.sm),
                          SizedBox(
                            height: 48,
                            child: Obx(() {
                              final item = controller.cartItemFor(
                                product.id,
                                pack.label,
                              );
                              return AnimatedSwitcher(
                                duration: motionOf(context, AppMotion.quick),
                                switchInCurve: AppMotion.enter,
                                switchOutCurve: AppMotion.exit,
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: ScaleTransition(
                                        scale: Tween(
                                          begin: 0.97,
                                          end: 1.0,
                                        ).animate(animation),
                                        child: child,
                                      ),
                                    ),
                                child: !product.available
                                    ? SizedBox(
                                        key: const ValueKey('not-available'),
                                        width: double.infinity,
                                        child: FilledButton(
                                          onPressed: null,
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size.fromHeight(
                                              48,
                                            ),
                                            padding: EdgeInsets.zero,
                                            disabledBackgroundColor:
                                                const Color(0xFFB0BEC5),
                                            disabledForegroundColor:
                                                Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                          child: Obx(
                                            () => Text(
                                              controller.tr('not_available'),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                    : item == null
                                    ? SizedBox(
                                        key: const ValueKey('add'),
                                        width: double.infinity,
                                        child: FilledButton(
                                          onPressed: () {
                                            HapticFeedback.mediumImpact();
                                            controller.addToCart(product, pack);
                                          },
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size.fromHeight(
                                              48,
                                            ),
                                            padding: EdgeInsets.zero,
                                            backgroundColor: AppColors.blue,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              side: const BorderSide(
                                                color: AppColors.hairlineStrong,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.add_rounded, size: 18),
                                              SizedBox(width: 3),
                                              Obx(
                                                () => Text(
                                                  controller.tr('add'),
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                    : QtyStepper(
                                        key: const ValueKey('qty'),
                                        expand: true,
                                        qty: item.qty,
                                        onChanged: (q) =>
                                            controller.setQty(item, q),
                                      ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Short, honest subtitle that fits one line on catalogue cards.
String _cardSubtitle(Product p) {
  if (p.pricePending) return 'Rice for everyday meals';
  if (p.category == 'Combos') return 'Three oils · 3 × 1 L';
  final dot = p.localName.indexOf('·');
  if (dot > 0) return p.localName.substring(0, dot).trim();
  if (p.localName.toLowerCase().contains('fine filtered')) {
    return 'Cold-pressed';
  }
  return p.localName;
}

/// Shared grid geometry so home & shop cards stay identical.
int productGridColumns(double width) => width > 980 ? 4 : (width > 640 ? 3 : 2);

double productCardExtent({
  required double availableWidth,
  required int columns,
  required double textScale,
}) {
  final colWidth =
      (availableWidth - AppSpace.page * 2 - 12 * (columns - 1)) / columns;
  final ts = textScale.clamp(1.0, 1.5);
  return colWidth + 94 + 60 * ts;
}
