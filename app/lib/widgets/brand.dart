import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Horizontal Mahidhara Farms wordmark (mark + name), aspect ratio kept.
/// `light` is for ink/dark surfaces. Never stretched.
class LeafLogo extends StatelessWidget {
  final double height;
  final bool light;
  const LeafLogo({super.key, this.height = 30, this.light = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Mahidhara Farms',
      child: Image.asset(
        light
            ? 'assets/images/logo_wordmark_light.png'
            : 'assets/images/logo_wordmark.png',
        height: height,
        fit: BoxFit.contain,
        cacheWidth: (height * 3.9 * MediaQuery.devicePixelRatioOf(context))
            .clamp(200, 1400)
            .round(),
      ),
    );
  }
}

/// Standalone leaf-M monogram (sprout growing out of the M).
class BrandMark extends StatelessWidget {
  final double size;
  final bool light;
  const BrandMark({super.key, this.size = 36, this.light = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Mahidhara Farms mark',
      child: Image.asset(
        light
            ? 'assets/images/logo_mark_light.png'
            : 'assets/images/logo_mark.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        cacheWidth:
            (size * MediaQuery.devicePixelRatioOf(context)).clamp(64, 600).round(),
      ),
    );
  }
}

/// Predictable 48dp back button used on every pushed screen.
class AppBackButton extends StatelessWidget {
  final bool light;
  const AppBackButton({super.key, this.light = false});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Back',
      onPressed: () {
        HapticFeedback.selectionClick();
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      },
      icon: Icon(
        Icons.arrow_back_rounded,
        color: light ? AppColors.onDark : AppColors.textPrimary,
      ),
    );
  }
}

/// Round 48dp icon button: hairline on light surfaces, frosted on dark.
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool onDark;
  final Color? iconColor;
  final Widget? badgeChild;
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.onDark = false,
    this.iconColor,
    this.badgeChild,
  });

  @override
  Widget build(BuildContext context) {
    final fg = iconColor ?? (onDark ? AppColors.onDark : AppColors.textPrimary);
    final bg = onDark
        ? Colors.white.withValues(alpha: 0.10)
        : AppColors.paper;
    final border = onDark ? AppColors.hairlineOnDark : AppColors.hairline;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: bg,
          shape: CircleBorder(side: BorderSide(color: border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onPressed!();
                  },
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: badgeChild ?? Icon(icon, size: 22, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Branded pull-to-refresh wrapper (used on home, orders, shop).
class BrandRefresh extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  const BrandRefresh({super.key, required this.onRefresh, required this.child});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.blue,
      backgroundColor: AppColors.paper,
      strokeWidth: 2.6,
      displacement: 36,
      child: child,
    );
  }
}
