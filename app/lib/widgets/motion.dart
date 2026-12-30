import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Custom page route with the app's spatial transition (fade + 10px rise).
/// Hero widgets keep spatial continuity for product images.
Route<T> appRoute<T>(Widget page, {RouteSettings? settings}) {
  return PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: AppMotion.standard,
    reverseTransitionDuration: AppMotion.quick,
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.of(context).disableAnimations) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
                  begin: const Offset(0, 0.02), end: Offset.zero)
              .animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Press feedback: scale 0.975 in 160ms, never shifts layout bounds.
class PressScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  const PressScale({super.key, required this.child, this.pressedScale = 0.975});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down && !reducedMotion(context) ? widget.pressedScale : 1,
        duration: motionOf(context, AppMotion.quick),
        curve: AppMotion.curve,
        child: widget.child,
      ),
    );
  }
}

/// One-time staggered fade + rise entrance. Transform/opacity only and
/// instant when the OS asks for reduced motion. Controllers are not kept
/// after the tween completes, so scrolling never replays it.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  final double distance;
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.distance = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (reducedMotion(context)) return child;
    final delayMs = (index.clamp(0, 7) * AppMotion.staggerStep);
    final total = AppMotion.slow + Duration(milliseconds: delayMs);
    final start = delayMs / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start.clamp(0, 0.6), 1, curve: AppMotion.enter),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
            offset: Offset(0, distance * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}
