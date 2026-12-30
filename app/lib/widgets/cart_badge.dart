import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';

/// Cart count badge that pops on every add-to-cart (cartPulse).
class CartBadge extends StatelessWidget {
  final Widget child;
  final bool onDark;
  const CartBadge({super.key, required this.child, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Obx(() {
      final count = controller.cartCount;
      final pulse = controller.cartPulse.value;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          if (count > 0)
            Positioned(
              right: -8,
              top: -7,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(pulse),
                tween: Tween(begin: reducedMotion(context) ? 1 : 1.38, end: 1),
                duration: motionOf(context, AppMotion.standard),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.sky,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: onDark ? AppColors.ink : AppColors.paper,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      color: AppColors.ink,
                      fontSize: 11,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}
