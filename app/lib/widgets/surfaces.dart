import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// White surface card with a hairline border and soft ink shadow.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;
  final bool shadow;
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.color,
    this.borderColor,
    this.radius = AppRadius.lg,
    this.onTap,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final bg = color ?? AppColors.paper;
    final content = Padding(padding: padding, child: child);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? AppColors.hairline),
    );
    // The surface is a real Material so ListTiles and ink ripples inside
    // cards paint their splashes on the card, not behind it.
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow ? AppShadows.card : null,
      ),
      child: Material(
        color: bg,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// Section heading: optional eyebrow, display title, muted subtitle, and
/// an optional trailing text action. No decorative rules.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? eyebrow;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool dark;
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.actionLabel,
    this.onAction,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = dark ? AppColors.onDark : AppColors.textPrimary;
    final subColor = dark ? AppColors.onDarkMuted : AppColors.textSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(eyebrow!.toUpperCase(),
                    style: AppText.overline.copyWith(
                        color: dark ? AppColors.skyOnDark : AppColors.blueDark)),
                const SizedBox(height: AppSpace.xs),
              ],
              Text(title,
                  style: AppText.section.copyWith(color: titleColor)),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpace.xs),
                Text(subtitle!,
                    style: AppText.bodyMuted.copyWith(color: subColor)),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.sm),
            child: TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor:
                    dark ? AppColors.skyOnDark : AppColors.blueDark,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(actionLabel!),
            ),
          ),
      ],
    );
  }
}

/// Order status chip — icon + text, never colour alone.
class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final isError = s.contains('reject') || s.contains('cancel') || s.contains('withdrawn');
    final isGood = !isError &&
        (s.contains('delivered') ||
            s.contains('verified') ||
            s.contains('collected') ||
            (s.contains('confirmed') && !s.contains('pending')));
    final isWaiting = !isError &&
        (s.contains('pending') || s.contains('verif'));
    final (icon, fg, bg) = isError
        ? (Icons.error_outline_rounded, AppColors.error, AppColors.errorSurface)
        : isGood
            ? (Icons.check_circle_outline_rounded, AppColors.success,
                AppColors.successSurface)
            : isWaiting
                ? (Icons.hourglass_top_rounded, AppColors.warning,
                    AppColors.warningSurface)
                : (Icons.receipt_long_outlined, AppColors.info, AppColors.infoSurface);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(status,
                style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    height: 1.25,
                    color: fg)),
          ),
        ],
      ),
    );
  }
}

/// Info / warning / success note with an icon.
class NoteBanner extends StatelessWidget {
  final IconData icon;
  final String? title;
  final String body;
  final NoteTone tone;
  const NoteBanner({
    super.key,
    required this.icon,
    this.title,
    required this.body,
    this.tone = NoteTone.info,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (tone) {
      NoteTone.info => (
          AppColors.infoSurface,
          AppColors.info,
          AppColors.info.withValues(alpha: 0.18)
        ),
      NoteTone.warning => (
          AppColors.warningSurface,
          AppColors.warning,
          AppColors.warningBorder
        ),
      NoteTone.success => (
          AppColors.successSurface,
          AppColors.success,
          AppColors.success.withValues(alpha: 0.25)
        ),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(title!,
                      style: AppText.label.copyWith(color: fg)),
                  const SizedBox(height: 2),
                ],
                Text(body,
                    style: AppText.caption.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                        height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum NoteTone { info, warning, success }

/// Small rounded info card used on the product page.
class InfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const InfoTile({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.iceDeep,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, color: AppColors.blueDark, size: 20),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.label),
                const SizedBox(height: 3),
                Text(body, style: AppText.bodyMuted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shimmer block for skeletons (shaped like real content when sized right).
class ShimmerBox extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;
  const ShimmerBox(
      {super.key, this.height = 16, this.width, this.radius = AppRadius.sm});

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !reducedMotion(context)) _anim.repeat();
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          final t = _anim.value;
          return Container(
            height: widget.height,
            width: widget.width,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(-1.6 + 3.2 * t, 0),
                end: Alignment(-0.6 + 3.2 * t, 0),
                colors: const [
                  AppColors.iceDeep,
                  AppColors.iceMute,
                  AppColors.iceDeep,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton shaped like a product card (used while local data loads).
class ProductCardSkeleton extends StatelessWidget {
  final double imageHeight;
  const ProductCardSkeleton({super.key, this.imageHeight = 160});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(height: imageHeight, radius: 0),
          const Padding(
            padding: EdgeInsets.all(AppSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(height: 15, width: 110),
                SizedBox(height: 8),
                ShimmerBox(height: 11, width: 80),
                SizedBox(height: 14),
                ShimmerBox(height: 18, width: 70),
                SizedBox(height: 12),
                ShimmerBox(height: 44, radius: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum EmptyArt { cart, orders, search, feedback }

/// Empty state with a hand-drawn (CustomPainter) illustration, honest
/// copy and a clear next step.
class EmptyStateView extends StatelessWidget {
  final EmptyArt art;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyStateView({
    super.key,
    this.art = EmptyArt.cart,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 168,
              height: 136,
              child: CustomPaint(painter: _EmptyArtPainter(art)),
            ),
            const SizedBox(height: AppSpace.xl),
            Text(title,
                textAlign: TextAlign.center, style: AppText.title),
            const SizedBox(height: AppSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: Text(message,
                  textAlign: TextAlign.center, style: AppText.bodyMuted),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpace.xl),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: FilledButton(
                    onPressed: onAction, child: Text(actionLabel!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyArtPainter extends CustomPainter {
  final EmptyArt kind;
  const _EmptyArtPainter(this.kind);

  Path _leafPath(Offset base, Offset tip, double width) {
    final mid = Offset((base.dx + tip.dx) / 2, (base.dy + tip.dy) / 2);
    final d = tip - base;
    final len = d.distance;
    final n = Offset(-d.dy / len, d.dx / len);
    final c1 = mid + n * width;
    final c2 = mid - n * width;
    return Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(c1.dx, c1.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(c2.dx, c2.dy, base.dx, base.dy)
      ..close();
  }

  void _sprout(Canvas canvas, Offset root, double scale) {
    final stem = Paint()
      ..color = AppColors.blue
      ..strokeWidth = 4 * scale
      ..strokeCap = StrokeCap.round;
    final top = root + Offset(0, -26 * scale);
    canvas.drawLine(root, top, stem);
    canvas.drawPath(
        _leafPath(top + const Offset(0, 2), top + Offset(24 * scale, -20 * scale), 8 * scale),
        Paint()..color = AppColors.sky);
    canvas.drawPath(
        _leafPath(top + const Offset(0, 4), top + Offset(-21 * scale, -16 * scale), 7 * scale),
        Paint()..color = AppColors.blue);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 + 4);
    // calm ice disc
    canvas.drawCircle(c, 60, Paint()..color = AppColors.iceDeep);
    canvas.drawCircle(
        c,
        60,
        Paint()
          ..color = AppColors.sky.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);

    final ink = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final blue = Paint()
      ..color = AppColors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case EmptyArt.cart:
        // tote bag with a sprout peeking out
        final bag = Path()
          ..moveTo(c.dx - 34, c.dy - 6)
          ..lineTo(c.dx - 28, c.dy + 38)
          ..quadraticBezierTo(c.dx, c.dy + 46, c.dx + 28, c.dy + 38)
          ..lineTo(c.dx + 34, c.dy - 6)
          ..close();
        canvas.drawPath(bag, Paint()..color = AppColors.paper);
        canvas.drawPath(bag, blue);
        final handle = Path()
          ..moveTo(c.dx - 16, c.dy - 6)
          ..quadraticBezierTo(c.dx, c.dy - 34, c.dx + 16, c.dy - 6);
        canvas.drawPath(handle, ink);
        canvas.drawLine(Offset(c.dx, c.dy + 6), Offset(c.dx, c.dy + 26),
            Paint()
              ..color = AppColors.hairlineStrong
              ..strokeWidth = 4
              ..strokeCap = StrokeCap.round);
        _sprout(canvas, Offset(c.dx, c.dy - 2), 0.82);
        break;
      case EmptyArt.orders:
        // receipt with torn bottom
        final receipt = Path()
          ..moveTo(c.dx - 30, c.dy - 40)
          ..lineTo(c.dx + 30, c.dy - 40)
          ..lineTo(c.dx + 30, c.dy + 30)
          ..lineTo(c.dx + 20, c.dy + 38)
          ..lineTo(c.dx + 10, c.dy + 30)
          ..lineTo(c.dx, c.dy + 38)
          ..lineTo(c.dx - 10, c.dy + 30)
          ..lineTo(c.dx - 20, c.dy + 38)
          ..lineTo(c.dx - 30, c.dy + 30)
          ..close();
        canvas.drawPath(receipt, Paint()..color = AppColors.paper);
        canvas.drawPath(receipt, ink);
        for (var i = 0; i < 3; i++) {
          canvas.drawLine(
              Offset(c.dx - 18, c.dy - 22 + i * 14),
              Offset(c.dx + (i == 1 ? 6 : 18), c.dy - 22 + i * 14),
              Paint()
                ..color = i == 0 ? AppColors.blue : AppColors.sky
                ..strokeWidth = 4
                ..strokeCap = StrokeCap.round);
        }
        canvas.drawLine(Offset(c.dx - 18, c.dy + 14), Offset(c.dx + 4, c.dy + 14),
            Paint()
              ..color = AppColors.hairlineStrong
              ..strokeWidth = 4
              ..strokeCap = StrokeCap.round);
        break;
      case EmptyArt.search:
        // magnifier with a leaf in the lens
        final lens = Offset(c.dx - 8, c.dy - 8);
        canvas.drawCircle(lens, 34, Paint()..color = AppColors.paper);
        canvas.drawCircle(lens, 34, ink);
        canvas.drawLine(Offset(lens.dx + 25, lens.dy + 25),
            Offset(lens.dx + 52, lens.dy + 52), ink);
        canvas.drawPath(
            _leafPath(lens + const Offset(-12, 12), lens + const Offset(14, -16), 10),
            Paint()..color = AppColors.sky);
        canvas.drawLine(Offset(lens.dx - 10, lens.dy + 12),
            Offset(lens.dx + 8, lens.dy - 8),
            Paint()
              ..color = AppColors.blue
              ..strokeWidth = 2.4
              ..strokeCap = StrokeCap.round);
        break;
      case EmptyArt.feedback:
        // speech bubble with a pen stroke
        final bubble = Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(c.dx, c.dy - 6), width: 86, height: 60),
              const Radius.circular(18)))
          ..moveTo(c.dx - 24, c.dy + 22)
          ..lineTo(c.dx - 34, c.dy + 40)
          ..lineTo(c.dx - 8, c.dy + 24);
        canvas.drawPath(bubble, Paint()..color = AppColors.paper);
        canvas.drawPath(bubble, blue);
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
              Offset(c.dx - 18 + i * 18, c.dy - 6),
              4,
              Paint()..color = i == 1 ? AppColors.sky : AppColors.blue);
        }
        break;
    }

    // seed accents
    final seed = Paint()..color = AppColors.blue.withValues(alpha: 0.5);
    canvas.drawOval(
        Rect.fromCenter(center: Offset(c.dx + 52, c.dy + 34), width: 7, height: 10),
        seed);
    canvas.drawOval(
        Rect.fromCenter(center: Offset(c.dx - 54, c.dy + 20), width: 5, height: 8),
        Paint()..color = AppColors.sky.withValues(alpha: 0.8));
  }

  @override
  bool shouldRepaint(_EmptyArtPainter old) => old.kind != kind;
}

/// Small helper for consistent floating snackbars with optional action.
void showAppSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(message),
    duration: const Duration(seconds: 3),
    action: actionLabel != null && onAction != null
        ? SnackBarAction(label: actionLabel, onPressed: onAction)
        : null,
  ));
}

/// Gentle error shake used when a form fails validation (2 oscillations).
class ShakeWidget extends StatefulWidget {
  final Widget child;
  const ShakeWidget({super.key, required this.child});

  @override
  State<ShakeWidget> createState() => ShakeWidgetState();
}

class ShakeWidgetState extends State<ShakeWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 320));

  void shake() {
    if (!mounted || reducedMotion(context)) return;
    _anim.forward(from: 0);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final t = _anim.value;
        final dx = t == 0 ? 0.0 : math.sin(t * math.pi * 4) * 8 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}
