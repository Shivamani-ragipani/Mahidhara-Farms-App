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
import 'support_screen.dart';

/// Bottom-navigation shell: Home / Shop / Cart / Orders / Support
/// (bottom-right). Profile is the top-right icon (index 5).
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
      SupportScreen(),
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
          // Profile is the top-right icon on the home app bar.
          body: LanguageSwitcher(
              child: IndexedStack(index: index, children: pages)),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index == 0 || index == 1 || index == 3)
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

  // (icon, selected icon, label key, shows cart badge)
  static const _tabs = <(IconData, IconData, String, bool)>[
    (Icons.home_outlined, Icons.home_rounded, 'home', false),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'shop', false),
    (Icons.shopping_bag_outlined, Icons.shopping_bag_rounded, 'cart', true),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'orders', false),
    (Icons.support_agent_rounded, Icons.support_agent_rounded, 'support', false),
  ];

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
          height: 74,
          child: Obx(() {
            final index = controller.tabIndex.value;
            controller.language.value; // rebuild labels on language change
            return LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / _tabs.length;
                const pillWidth = 58.0;
                return Stack(
                  children: [
                    // One pill glides between tabs instead of popping per icon.
                    AnimatedPositioned(
                      duration: motionOf(context, AppMotion.standard),
                      curve: AppMotion.curve,
                      left: itemWidth * index + (itemWidth - pillWidth) / 2,
                      top: 11,
                      width: pillWidth,
                      height: 32,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.blueDark, AppColors.blue],
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          boxShadow: AppShadows.cta,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          _NavItem(
                            label: controller.tr(_tabs[i].$3),
                            icon: _tabs[i].$1,
                            selectedIcon: _tabs[i].$2,
                            selected: i == index,
                            index: i,
                            showCartBadge: _tabs[i].$4,
                          ),
                      ],
                    ),
                  ],
                );
              },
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
      size: 24,
      color: selected ? AppColors.onDark : AppColors.textTertiary,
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
              SizedBox(height: 32, child: Center(child: iconWidget)),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: motionOf(context, AppMotion.standard),
                curve: AppMotion.curve,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontFamilyFallback: const ['NotoSansTelugu'],
                  fontSize: 12.5,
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
