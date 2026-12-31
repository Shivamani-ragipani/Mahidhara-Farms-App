import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  void _removeWithUndo(
      BuildContext context, AppController controller, CartItem item) {
    final product = controller.lookupProduct(item.productId);
    final removed = CartItem(
        productId: item.productId,
        packLabel: item.packLabel,
        price: item.price,
        qty: item.qty);
    controller.removeFromCart(item);
    HapticFeedback.mediumImpact();
    showAppSnack(
      context,
      'Removed ${product?.name ?? item.productId} (${removed.packLabel})',
      actionLabel: 'Undo',
      onAction: () {
        if (product != null) {
          controller.addToCart(
              product, PackOption(removed.packLabel, removed.price),
              qty: removed.qty);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return SafeArea(
      child: Obx(() {
        if (controller.cart.isEmpty) {
          return const _EmptyCart();
        }
        final subtotal = controller.subtotal;
        final belowMinimum = !Pricing.meetsMinimum(subtotal,
            minimum: controller.settings.value.minimumOrderRupees);
        final freeAbove = controller.settings.value.freeDeliveryAboveRupees;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.page, AppSpace.xl, AppSpace.page, AppSpace.xxl),
                children: [
                  SectionHeader(
                    eyebrow: 'Cart',
                    title: controller.tr('your_cart'),
                    subtitle:
                        '${controller.cartCount} item${controller.cartCount == 1 ? '' : 's'} · check the bill before you order.',
                  ),
                  const SizedBox(height: AppSpace.lg),
                  const Text('Delivery is FREE', style: AppText.label),
                  const SizedBox(height: AppSpace.lg),
                  for (var i = 0; i < controller.cart.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.md),
                      child: FadeSlideIn(
                        index: i,
                        child: _CartItemCard(
                          item: controller.cart[i],
                          onRemove: () => _removeWithUndo(
                              context, controller, controller.cart[i]),
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpace.xs),
                  _BillCard(controller: controller, freeAbove: freeAbove),
                  if (controller.cartHasPricePending) ...[
                    const SizedBox(height: AppSpace.md),
                    const NoteBanner(
                      icon: Icons.info_outline_rounded,
                      title: 'Biyyam price to confirm',
                      body:
                          'Your cart includes Biyyam (rice), whose pack price is still indicative. The company will confirm it with you.',
                      tone: NoteTone.warning,
                    ),
                  ],
                  if (belowMinimum) ...[
                    const SizedBox(height: AppSpace.md),
                    NoteBanner(
                      icon: Icons.info_outline_rounded,
                      title: 'Minimum order not reached',
                      body:
                          'Minimum order is ${formatInr(controller.settings.value.minimumOrderRupees)}. Add ${formatInr(controller.settings.value.minimumOrderRupees - subtotal)} more to continue.',
                      tone: NoteTone.warning,
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.page, AppSpace.md, AppSpace.page, AppSpace.md),
              decoration: const BoxDecoration(
                color: AppColors.paper,
                border: Border(top: BorderSide(color: AppColors.hairline)),
                boxShadow: AppShadows.bar,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PressScale(
                    child: FilledButton(
                      onPressed: belowMinimum
                          ? null
                          : () => Navigator.of(context)
                              .push(appRoute(const CheckoutScreen())),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Proceed to Checkout'),
                            const SizedBox(width: 8),
                            Text('· ${formatInr(controller.total)}',
                                style: const TextStyle(fontFeatures: [
                                  FontFeature.tabularFigures()
                                ])),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const Text(
                    'Pay by UPI or Cash on Delivery. Delivery is FREE.',
                    textAlign: TextAlign.center,
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.page, AppSpace.xl, AppSpace.page, 0),
          child: SectionHeader(
              eyebrow: controller.tr('cart'),
              title: controller.tr('your_cart')),
        ),
        Expanded(
          child: EmptyStateView(
            art: EmptyArt.cart,
            title: 'Your cart is resting',
            message:
                'Nothing in it yet. Cold-pressed oils and farm staples are a tap away.',
            actionLabel: 'Browse products',
            onAction: () => controller.tabIndex.value = 0,
          ),
        ),
      ],
    );
  }
}

class _CartItemCard extends StatelessWidget {
  final CartItem item;
  final VoidCallback onRemove;
  const _CartItemCard({required this.item, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final product = controller.lookupProduct(item.productId);
    final pending = product?.pricePending ?? false;
    return Dismissible(
      key: ValueKey(item.key),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpace.xl),
        decoration: BoxDecoration(
          color: AppColors.errorSurface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline_rounded, color: AppColors.error),
            SizedBox(height: 3),
            Text('Remove',
                style: TextStyle(
                    fontFamily: 'Manrope',
                    color: AppColors.error,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5)),
          ],
        ),
      ),
      onDismissed: (_) => onRemove(),
      child: SurfaceCard(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Image.asset(
                    product?.image ?? 'assets/images/logo_mark.png',
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    cacheWidth:
                        (72 * MediaQuery.devicePixelRatioOf(context)).round(),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product?.name ?? item.productId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.cardTitle),
                      const SizedBox(height: 3),
                      Text('${item.packLabel} · ${formatInr(item.price)} each',
                          style: AppText.caption),
                      if (pending) ...[
                        const SizedBox(height: 4),
                        Text('Price to confirm',
                            style: AppText.caption
                                .copyWith(color: AppColors.warning)),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove ${product?.name ?? item.productId}',
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                QtyStepper(
                  qty: item.qty,
                  onChanged: (q) {
                    if (q <= 0) {
                      onRemove();
                    } else {
                      controller.setQty(item, q);
                    }
                  },
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedSwitcher(
                        duration: motionOf(context, AppMotion.quick),
                        child: Text(formatInr(item.lineTotal),
                            key: ValueKey(item.lineTotal),
                            style: AppText.price.copyWith(fontSize: 18)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  final AppController controller;
  final int freeAbove;
  const _BillCard({required this.controller, required this.freeAbove});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.receipt_long_outlined,
                  color: AppColors.blueDark, size: 20),
              SizedBox(width: AppSpace.sm),
              Text('Bill details', style: AppText.label),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          _row('Subtotal', formatInr(controller.subtotal)),
          const SizedBox(height: AppSpace.sm),
          _row(
            'Delivery',
            controller.deliveryFee == 0
                ? 'FREE'
                : formatInr(controller.deliveryFee),
            valueColor: controller.deliveryFee == 0 ? AppColors.success : null,
          ),
          if (controller.deliveryFee > 0) ...[
            const SizedBox(height: 4),
            Text(
                'Free delivery on orders of ${formatInr(freeAbove)} and above.',
                style: AppText.caption.copyWith(fontSize: 11.5)),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Divider(),
          ),
          _row('Total', formatInr(controller.total), bold: true),
        ],
      ),
    );
  }

  Widget _row(String label, String value,
      {bool bold = false, Color? valueColor}) {
    return Row(
      children: [
        Expanded(
          child: Text(label,
              style: bold
                  ? AppText.label.copyWith(fontSize: 15.5)
                  : AppText.bodyMuted),
        ),
        Text(value,
            style: bold
                ? AppText.price.copyWith(fontSize: 20)
                : AppText.bodyStrong.copyWith(
                    color: valueColor ?? AppColors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()])),
      ],
    );
  }
}
