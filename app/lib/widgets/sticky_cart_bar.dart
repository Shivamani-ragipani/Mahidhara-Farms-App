import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Floating "view cart" bar shown above the bottom navigation while the
/// cart has items. Ink surface for depth; sky carries the count.
class StickyCartBar extends StatelessWidget {
  final VoidCallback onTap;
  const StickyCartBar({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Obx(() {
      final count = controller.cartCount;
      return AnimatedSize(
        duration: motionOf(context, AppMotion.standard),
        curve: AppMotion.curve,
        alignment: Alignment.bottomCenter,
        child: count == 0
            ? const SizedBox(width: double.infinity, height: 0)
            : Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.page, AppSpace.sm, AppSpace.page, AppSpace.sm),
                child: Semantics(
                  button: true,
                  label: 'View cart, $count items, ${formatInr(controller.subtotal)}',
                  child: PressScale(
                    child: Container(
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        boxShadow: AppShadows.raised,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onTap();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    color: AppColors.sky,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.shopping_bag_outlined,
                                      size: 18, color: AppColors.ink),
                                ),
                                const SizedBox(width: AppSpace.md),
                                Expanded(
                                  child: AnimatedSwitcher(
                                    duration: motionOf(context, AppMotion.quick),
                                    child: Text(
                                      '$count item${count == 1 ? '' : 's'} · ${formatInr(controller.subtotal)}',
                                      key: ValueKey('$count-${controller.subtotal}'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Manrope',
                                        fontFamilyFallback: ['NotoSansTelugu'],
                                        color: AppColors.onDark,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                        fontFeatures: [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpace.sm),
                                const Text('View cart',
                                    style: TextStyle(
                                        fontFamily: 'Manrope',
                                        color: AppColors.onDark,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5)),
                                const SizedBox(width: 4),
                                const Icon(Icons.arrow_forward_rounded,
                                    color: AppColors.sky, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      );
    });
  }
}
