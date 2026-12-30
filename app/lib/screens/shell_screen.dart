import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'cart_screen.dart';
import 'home_screen.dart';
import 'orders_profile.dart';
import 'shop_screen.dart';

/// Bottom-navigation shell: Home / Shop / Cart / Orders / Profile.
class ShellScreen extends StatelessWidget {
  const ShellScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    const pages = [
      HomeScreen(),
      CategoriesScreen(),
      CartScreen(),
      OrdersScreen(),
      ProfileScreen(),
    ];
    return Obx(() {
      final index = controller.tabIndex.value;
      return PopScope(
        canPop: index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && controller.tabIndex.value != 0) {
            HapticFeedback.selectionClick();
            controller.tabIndex.value = 0;
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.ice,
          body: Stack(children: [
            IndexedStack(index: index, children: pages),
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              right: 12,
              child: Material(
                color: AppColors.paper,
                shape: const CircleBorder(
                    side: BorderSide(color: AppColors.hairline)),
                child: IconButton(
                  tooltip: 'Profile',
                  icon: const Icon(Icons.person_rounded,
                      color: AppColors.blueDark),
                  onPressed: () => controller.tabIndex.value = 4,
                ),
              ),
            ),
          ]),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index != 2)
                StickyCartBar(onTap: () => controller.tabIndex.value = 2),
              const _AppBottomNav(),
            ],
          ),
        ),
      );
    });
  }
}

class _AppBottomNav extends StatelessWidget {
  const _AppBottomNav();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.paper,
        border: Border(top: BorderSide(color: AppColors.hairline)),
        boxShadow: AppShadows.bar,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Obx(() {
            final index = controller.tabIndex.value;
            return Row(
              children: [
                _NavItem(
                  label: 'Home',
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  selected: index == 0,
                  index: 0,
                ),
                _NavItem(
                  label: 'Shop',
                  icon: Icons.grid_view_outlined,
                  selectedIcon: Icons.grid_view_rounded,
                  selected: index == 1,
                  index: 1,
                ),
                _NavItem(
                  label: 'Cart',
                  icon: Icons.shopping_bag_outlined,
                  selectedIcon: Icons.shopping_bag_rounded,
                  selected: index == 2,
                  index: 2,
                  showCartBadge: true,
                ),
                _NavItem(
                  label: 'Orders',
                  icon: Icons.receipt_long_outlined,
                  selectedIcon: Icons.receipt_long_rounded,
                  selected: index == 3,
                  index: 3,
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final int index;
  final bool showCartBadge;
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.index,
    this.showCartBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    Widget iconWidget = Icon(
      selected ? selectedIcon : icon,
      size: 22,
      color: selected ? AppColors.sky : AppColors.textTertiary,
    );
    if (showCartBadge) {
      iconWidget = CartBadge(onDark: selected, child: iconWidget);
    }
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            controller.tabIndex.value = index;
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: motionOf(context, AppMotion.standard),
                curve: AppMotion.curve,
                width: selected ? 54 : 42,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? AppColors.ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Center(child: iconWidget),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: motionOf(context, AppMotion.standard),
                curve: AppMotion.curve,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontFamilyFallback: const ['NotoSansTelugu'],
                  fontSize: 11.5,
                  height: 1.15,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.blueDeep : AppColors.textTertiary,
                ),
                child: Text(label, maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
