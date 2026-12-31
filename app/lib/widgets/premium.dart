import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';

/// One frame of the home hero.
class HeroSlide {
  final String image;
  final String eyebrow;
  final String title;
  final String subtitle;
  final String ctaKey;
  final String? productId;

  /// `true` for lifestyle photography that fills the whole card. Product pack
  /// shots keep their own light backdrop and sit on the right 60%.
  final bool fullBleed;

  const HeroSlide({
    required this.image,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.ctaKey = 'see_product',
    this.productId,
    this.fullBleed = false,
  });
}

/// Premium home hero: a slow, pausable 3D cover-flow of real product photos.
///
/// Every slide moves on its own depth plane (image at −22px, text at +0),
/// shrinks and turns slightly in Y while it is leaving the stage — the
/// "2.5D" effect that keeps 60fps on low-end phones. Motion switches off when
/// the OS asks for reduced motion; the carousel stays swipeable and tappable.
class HeroShowcase extends StatefulWidget {
  final AppController controller;
  final List<HeroSlide> slides;
  final ValueChanged<HeroSlide> onSlideTap;
  final Duration interval;
  const HeroShowcase({
    super.key,
    required this.controller,
    required this.slides,
    required this.onSlideTap,
    this.interval = const Duration(milliseconds: 4600),
  });

  @override
  State<HeroShowcase> createState() => _HeroShowcaseState();
}

class _HeroShowcaseState extends State<HeroShowcase> {
  final _pages = PageController(viewportFraction: 0.9);
  Timer? _auto;
  int _index = 0;
  bool _touching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startAuto());
  }

  void _startAuto() {
    _auto?.cancel();
    if (!mounted || widget.slides.length < 2 || reducedMotion(context)) return;
    _auto = Timer.periodic(widget.interval, (_) {
      if (!mounted || _touching || !_pages.hasClients) return;
      final next = (_index + 1) % widget.slides.length;
      _pages.animateToPage(next,
          duration: motionOf(context, AppMotion.hero), curve: AppMotion.enter);
    });
  }

  void _hold() {
    _touching = true;
    _auto?.cancel();
  }

  void _release() {
    if (!_touching) return;
    _touching = false;
    _startAuto();
  }

  void _goTo(int i) {
    HapticFeedback.selectionClick();
    if (!_pages.hasClients) return;
    _pages.animateToPage(i,
        duration: motionOf(context, AppMotion.slow), curve: AppMotion.enter);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = widget.slides;
    if (slides.isEmpty) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final ts = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.25);
    final height = (width * 0.68).clamp(232.0, 308.0) * ts;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Listener(
            onPointerDown: (_) => _hold(),
            onPointerUp: (_) => _release(),
            onPointerCancel: (_) => _release(),
            child: PageView.builder(
              controller: _pages,
              itemCount: slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => _ParallaxSlide(
                pages: _pages,
                index: i,
                slide: slides[i],
                controller: widget.controller,
                onTap: () => widget.onSlideTap(slides[i]),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        _Dots(count: slides.length, index: _index, onTap: _goTo),
      ],
    );
  }
}

class _ParallaxSlide extends StatelessWidget {
  final PageController pages;
  final int index;
  final HeroSlide slide;
  final AppController controller;
  final VoidCallback onTap;

  const _ParallaxSlide({
    required this.pages,
    required this.index,
    required this.slide,
    required this.controller,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pages,
      builder: (context, _) {
        var delta = 0.0;
        if (pages.hasClients && pages.position.haveDimensions) {
          delta = (pages.page ?? index.toDouble()) - index;
        }
        final distance = delta.abs().clamp(0.0, 1.0);
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateY(delta * 0.16)
          ..scaleByDouble(1 - distance * 0.06, 1 - distance * 0.06, 1, 1);
        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: Opacity(
            opacity: (1 - distance * 0.35).clamp(0.0, 1.0),
            child: _HeroCard(
              slide: slide,
              parallax: delta.clamp(-1.0, 1.0),
              controller: controller,
              onTap: onTap,
            ),
          ),
        );
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  final HeroSlide slide;
  final double parallax;
  final AppController controller;
  final VoidCallback onTap;

  const _HeroCard({
    required this.slide,
    required this.parallax,
    required this.controller,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.xl);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: AppShadows.hero,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            color: AppColors.blueDeep,
            child: InkWell(
              onTap: onTap,
              child: Semantics(
                button: true,
                label:
                    '${slide.eyebrow}. ${slide.title.replaceAll('\n', ' ')}. ${slide.subtitle}',
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        const DecoratedBox(
                            decoration:
                                BoxDecoration(gradient: AppGradients.deep)),
                        if (slide.fullBleed)
                          Transform.translate(
                            offset: Offset(parallax * -22, 0),
                            child: Transform.scale(
                              scale: 1.08,
                              child: Image.asset(
                                slide.image,
                                fit: BoxFit.cover,
                                alignment: Alignment.centerRight,
                                cacheWidth: (w * 2).round(),
                                errorBuilder: _brokenImage,
                              ),
                            ),
                          )
                        else
                          Positioned(
                            top: 0,
                            bottom: 0,
                            right: -28,
                            width: w * 0.62 + 28,
                            child: Transform.translate(
                              offset: Offset(parallax * -22, 0),
                              child: Image.asset(
                                slide.image,
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                cacheWidth: (w * 1.4).round(),
                                errorBuilder: _brokenImage,
                              ),
                            ),
                          ),
                        const DecoratedBox(
                          decoration:
                              BoxDecoration(gradient: AppGradients.heroScrim),
                        ),
                        Positioned(
                          left: AppSpace.lg,
                          right: w * 0.36,
                          top: AppSpace.md,
                          bottom: AppSpace.lg,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Eyebrow(text: slide.eyebrow),
                              const SizedBox(height: AppSpace.sm),
                              Text(
                                slide.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.hero,
                              ),
                              const SizedBox(height: AppSpace.xs),
                              Text(
                                slide.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontFamilyFallback: [
                                    'NotoSansTelugu',
                                    'NotoSansDevanagari'
                                  ],
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                  color: AppColors.onDarkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpace.md),
                              _CtaPill(label: controller.tr(slide.ctaKey)),
                            ],
                          ),
                        ),
                        const Positioned(
                          right: AppSpace.md,
                          top: AppSpace.md,
                          child: _FreeChip(),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _brokenImage(
          BuildContext context, Object error, StackTrace? stack) =>
      const ColoredBox(color: AppColors.iceDeep);
}

class _Eyebrow extends StatelessWidget {
  final String text;
  const _Eyebrow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.onDark.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.hairlineOnDark),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.eco_rounded, size: 12, color: AppColors.skyOnDark),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                height: 1.2,
                color: AppColors.onDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CtaPill extends StatelessWidget {
  final String label;
  const _CtaPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppShadows.tile,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 13,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: AppColors.blueDark,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_rounded,
              size: 16, color: AppColors.blueDark),
        ],
      ),
    );
  }
}

class _FreeChip extends StatelessWidget {
  const _FreeChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.paper.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_shipping_rounded,
              size: 13, color: AppColors.blue),
          SizedBox(width: 4),
          Text(
            'FREE delivery',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: AppColors.blueDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int index;
  final ValueChanged<int> onTap;
  const _Dots({required this.count, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Semantics(
            button: true,
            selected: i == index,
            label: 'Slide ${i + 1} of $count',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: SizedBox(
                width: 28,
                height: 26,
                child: Center(
                  child: AnimatedContainer(
                    duration: motionOf(context, AppMotion.standard),
                    curve: AppMotion.curve,
                    width: i == index ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == index
                          ? AppColors.blue
                          : AppColors.hairlineStrong,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Proud, always-visible delivery promise: free on every order.
class DeliveryPromiseBar extends StatelessWidget {
  const DeliveryPromiseBar({super.key});

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.textScalerOf(context).scale(1) > 1.12;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        gradient: AppGradients.leaf,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadows.cta,
      ),
      child: Row(
        children: [
          const Icon(Icons.local_shipping_rounded,
              size: 20, color: AppColors.onDark),
          const SizedBox(width: AppSpace.sm),
          const Expanded(
            child: Text(
              'FREE delivery on every order',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontFamilyFallback: ['NotoSansTelugu', 'NotoSansDevanagari'],
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: AppColors.onDark,
              ),
            ),
          ),
          if (!compact) ...[
            Container(
              width: 1,
              height: 18,
              color: AppColors.onDark.withValues(alpha: 0.3),
            ),
            const SizedBox(width: AppSpace.sm),
            const Text(
              'UPI or Cash on Delivery',
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.2,
                color: AppColors.onBlueMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pointer-driven 3D tilt with a soft lift. Subtle (max 7°), cheap (one
/// transform), and completely off when the OS asks for reduced motion.
class Tilt3D extends StatefulWidget {
  final Widget child;
  final double maxTiltDegrees;
  final double perspective;
  final bool enabled;
  const Tilt3D({
    super.key,
    required this.child,
    this.maxTiltDegrees = 7,
    this.perspective = 0.0012,
    this.enabled = true,
  });

  @override
  State<Tilt3D> createState() => _Tilt3DState();
}

class _Tilt3DState extends State<Tilt3D> {
  Offset _target = Offset.zero;
  bool _lifted = false;

  void _aim(Offset local, Size size) {
    if (!widget.enabled || reducedMotion(context)) return;
    if (size.width <= 0 || size.height <= 0) return;
    final dx = (local.dx / size.width * 2 - 1).clamp(-1.0, 1.0);
    final dy = (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0);
    setState(() {
      _target = Offset(dx, dy);
      _lifted = true;
    });
  }

  void _rest() {
    if (!_lifted && _target == Offset.zero) return;
    setState(() {
      _target = Offset.zero;
      _lifted = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) => _aim(e.localPosition, size),
          onPointerMove: (e) {
            if (_lifted) _aim(e.localPosition, size);
          },
          onPointerUp: (_) => _rest(),
          onPointerCancel: (_) => _rest(),
          child: TweenAnimationBuilder<Offset>(
            tween: Tween<Offset>(end: _target),
            duration: motionOf(context, const Duration(milliseconds: 150)),
            curve: Curves.easeOut,
            builder: (context, o, child) {
              final full = widget.maxTiltDegrees * math.pi / 180;
              final transform = Matrix4.identity()
                ..setEntry(3, 2, widget.perspective)
                ..rotateX(-o.dy * full)
                ..rotateY(o.dx * full);
              return Transform(
                alignment: Alignment.center,
                transform: transform,
                child: AnimatedScale(
                  scale: _lifted ? 1.02 : 1.0,
                  duration: motionOf(context, AppMotion.standard),
                  curve: AppMotion.curve,
                  child: child,
                ),
              );
            },
            child: widget.child,
          ),
        );
      },
    );
  }
}
