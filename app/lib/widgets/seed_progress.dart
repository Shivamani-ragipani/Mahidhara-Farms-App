import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/services.dart';
import '../theme/app_theme.dart';

/// Signature detail: the "seed line". A seed sits on a hairline thread;
/// as progress crosses the line it grows a stem and two leaves.
/// Used for the free-delivery meter so the brand's seed-to-plate idea is
/// part of the commerce itself, not decoration.
class SeedProgress extends StatelessWidget {
  final double progress;
  final double height;
  final Color fill;
  final Color track;
  final bool onDark;
  const SeedProgress({
    super.key,
    required this.progress,
    this.height = 44,
    this.fill = AppColors.blue,
    this.track = AppColors.iceDeep,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _SeedPainter(
            progress: progress.clamp(0.0, 1.0),
            fill: fill,
            track: onDark ? AppColors.hairlineOnDark : track,
            leaf: onDark ? AppColors.skyOnDark : AppColors.sky,
            vein: onDark ? AppColors.ink : AppColors.ice,
          ),
        ),
      ),
    );
  }
}

class _SeedPainter extends CustomPainter {
  final double progress;
  final Color fill;
  final Color track;
  final Color leaf;
  final Color vein;
  const _SeedPainter({
    required this.progress,
    required this.fill,
    required this.track,
    required this.leaf,
    required this.vein,
  });

  Path _leaf(Offset base, Offset tip, double width) {
    final mid = Offset((base.dx + tip.dx) / 2, (base.dy + tip.dy) / 2);
    final d = tip - base;
    final len = d.distance;
    if (len == 0) return Path();
    final n = Offset(-d.dy / len, d.dx / len);
    final c1 = mid + n * width;
    final c2 = mid - n * width;
    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(c1.dx, c1.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(c2.dx, c2.dy, base.dx, base.dy)
      ..close();
    return path;
  }

  void _sprout(Canvas canvas, Offset root, double p, double scale) {
    final stemH = (6 + 15 * p) * scale;
    final stemTop = root + Offset(0, -stemH);
    final stem = Paint()
      ..color = leaf
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * scale
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(root, stemTop, stem);

    if (p > 0.08) {
      final leafGrow = ((p - 0.08) / 0.92).clamp(0.0, 1.0);
      final l = (11 + 8 * leafGrow) * scale;
      // right leaf
      final rightTip = stemTop + Offset(l * 0.95, -l * 0.55 * leafGrow - 1);
      canvas.drawPath(_leaf(stemTop + const Offset(0, 1), rightTip, 4.2 * scale),
          Paint()..color = leaf);
      // left leaf, a touch smaller
      final leftTip = stemTop + Offset(-l * 0.82, -l * 0.46 * leafGrow - 1);
      canvas.drawPath(
          _leaf(stemTop + const Offset(1, 2), leftTip, 3.7 * scale),
          Paint()..color = leaf);
      // tiny vein highlights
      final veinPaint = Paint()
        ..color = vein
        ..strokeWidth = 1.1 * scale
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(stemTop + const Offset(0, 2),
          stemTop + (rightTip - stemTop) * 0.62, veinPaint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 10.0;
    final y = size.height - 9;
    final start = Offset(pad + 6, y);
    final end = Offset(size.width - pad - 18, y);
    final lineLen = end.dx - start.dx;
    if (lineLen <= 0) return;

    final trackPaint = Paint()
      ..color = track
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(start, end, trackPaint);

    final x = start.dx + lineLen * progress;
    final node = Offset(x, y);

    if (progress > 0) {
      final fillPaint = Paint()
        ..color = fill
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(start, node, fillPaint);
    }

    // seed at the current node; when idle it is just a seed
    if (progress <= 0.001) {
      final seed = Paint()..color = fill;
      canvas.drawOval(
          Rect.fromCenter(center: node, width: 9, height: 13), seed);
      final shine = Paint()..color = AppColors.skySoft;
      canvas.drawOval(
          Rect.fromCenter(center: node + const Offset(-1.6, -2.2), width: 2.4, height: 4.2),
          shine);
    } else {
      _sprout(canvas, node + const Offset(0, -3), progress, 1.0);
      // ground node dot
      canvas.drawCircle(node, 4.2, Paint()..color = fill);
      if (progress >= 0.999) {
        canvas.drawCircle(node, 7.5, Paint()..color = fill.withValues(alpha: 0.18));
      }
    }
  }

  @override
  bool shouldRepaint(_SeedPainter old) =>
      old.progress != progress ||
      old.fill != fill ||
      old.track != track ||
      old.leaf != leaf;
}

/// Cart / checkout banner: "Add ₹X more for free delivery" with the seed
/// line growing as the subtotal approaches the free-delivery threshold.
class FreeDeliveryProgress extends StatelessWidget {
  final int subtotal;
  final int freeAbove;
  const FreeDeliveryProgress({
    super.key,
    required this.subtotal,
    required this.freeAbove,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = Pricing.amountToFreeDelivery(subtotal, freeAbove: freeAbove);
    final fraction = freeAbove <= 0 ? 1.0 : (subtotal / freeAbove).clamp(0.0, 1.0);
    final done = remaining == 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
            color: done ? AppColors.success.withValues(alpha: 0.35) : AppColors.hairline),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  done
                      ? 'Free delivery unlocked'
                      : 'Add ${formatInr(remaining)} more for free delivery',
                  style: AppText.label.copyWith(
                      color: done ? AppColors.success : AppColors.textPrimary),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Text('${formatInr(subtotal)} / ${formatInr(freeAbove)}',
                  style: AppText.caption),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: motionOf(context, AppMotion.slow),
            curve: AppMotion.enter,
            builder: (context, value, _) =>
                SeedProgress(progress: value, height: 42),
          ),
        ],
      ),
    );
  }
}

/// Checkout / order progress thread with three labelled nodes. Only the
/// steps that actually happened are filled — no fake progress.
class SeedlineStepper extends StatelessWidget {
  final List<(String, IconData)> steps;
  final int current;
  final bool dark;
  const SeedlineStepper({
    super.key,
    required this.steps,
    required this.current,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final labelColor = dark ? AppColors.onDark : AppColors.textPrimary;
    final muted = dark ? AppColors.onDarkMuted : AppColors.textTertiary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 21),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: i <= current ? 1 : 0),
                  duration: motionOf(context, AppMotion.standard),
                  curve: AppMotion.enter,
                  builder: (context, t, _) => Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Color.lerp(
                          dark ? AppColors.hairlineOnDark : AppColors.hairlineStrong,
                          AppColors.sky,
                          t),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
              ),
            ),
          SizedBox(
            width: 74,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: motionOf(context, AppMotion.standard),
                  curve: AppMotion.curve,
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: i < current
                        ? AppColors.blue
                        : i == current
                            ? (dark ? AppColors.sky : AppColors.ink)
                            : (dark ? Colors.transparent : AppColors.paper),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i <= current
                          ? (i == current && dark ? AppColors.sky : AppColors.blue)
                          : (dark ? AppColors.hairlineOnDark : AppColors.hairlineStrong),
                    ),
                  ),
                  child: Icon(
                    i < current ? Icons.check_rounded : steps[i].$2,
                    size: 19,
                    color: i < current
                        ? AppColors.onDark
                        : i == current
                            ? (dark ? AppColors.ink : AppColors.onDark)
                            : muted,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  steps[i].$1,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: AppText.caption.copyWith(
                    fontSize: 11.5,
                    color: i == current ? labelColor : muted,
                    fontWeight: i == current ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Tasteful one-time leaf burst used behind the order-success badge.
/// Pure CustomPainter + one AnimationController; disabled for reduced motion.
class LeafBurst extends StatefulWidget {
  final double size;
  final Widget child;
  const LeafBurst({super.key, this.size = 190, required this.child});

  @override
  State<LeafBurst> createState() => _LeafBurstState();
}

class _LeafBurstState extends State<LeafBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.celebration,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (reducedMotion(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                size: Size.square(widget.size),
                painter: _BurstPainter(_c.value),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  final double t;
  const _BurstPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final eased = Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));
    final fade = (1 - Curves.easeInCubic.transform(t.clamp(0.35, 1.0)) / 0.65)
        .clamp(0.0, 1.0);
    const count = 10;
    for (var i = 0; i < count; i++) {
      final angle = (-math.pi * 0.95) + (math.pi * 0.9) * (i / (count - 1));
      final dist = (size.width * 0.28) + eased * size.width * 0.22;
      final p = c + Offset(math.cos(angle), math.sin(angle) * 0.86) * dist;
      final s = (1 - eased * 0.35) * 9;
      final rot = angle + math.pi / 2 + eased * 0.6;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rot);
      final paint = Paint()
        ..color = (i.isEven ? AppColors.sky : AppColors.blue)
            .withValues(alpha: 0.85 * fade);
      final path = Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(s * 0.85, -s * 0.15, 0, s)
        ..quadraticBezierTo(-s * 0.85, -s * 0.15, 0, -s)
        ..close();
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
