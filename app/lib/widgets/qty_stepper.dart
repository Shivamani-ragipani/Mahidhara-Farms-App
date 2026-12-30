import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Quantity stepper with a rolling number. 48dp touch targets, haptic tick.
/// `filled` switches to the solid blue variant for dark/commerce bars.
class QtyStepper extends StatefulWidget {
  final int qty;
  final ValueChanged<int> onChanged;
  final bool expand;
  final bool filled;
  final bool removeAtZero;
  const QtyStepper({
    super.key,
    required this.qty,
    required this.onChanged,
    this.expand = false,
    this.filled = false,
    this.removeAtZero = false,
  });

  @override
  State<QtyStepper> createState() => _QtyStepperState();
}

class _QtyStepperState extends State<QtyStepper> {
  int _lastQty = 1;

  @override
  void initState() {
    super.initState();
    _lastQty = widget.qty;
  }

  @override
  void didUpdateWidget(covariant QtyStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.qty != widget.qty) _lastQty = oldWidget.qty;
  }

  void _tap(int next) {
    HapticFeedback.selectionClick();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.filled ? AppColors.onDark : AppColors.textPrimary;
    final icon = widget.filled ? AppColors.onDark : AppColors.blueDark;
    final bg = widget.filled ? AppColors.blue : AppColors.paper;
    final border =
        widget.filled ? AppColors.blue : AppColors.hairlineStrong;
    final qty = widget.qty;
    final goingUp = qty >= _lastQty;
    final canRemove = qty > 0;

    return Container(
      height: 48,
      width: widget.expand ? double.infinity : null,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: border, width: 1.1),
        boxShadow: widget.filled ? AppShadows.cta : null,
      ),
      child: Row(
        mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment:
            widget.expand ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
        children: [
          _StepperButton(
            icon: Icons.remove_rounded,
            label: canRemove ? 'Decrease quantity' : 'Minimum quantity',
            color: canRemove ? icon : icon.withValues(alpha: 0.35),
            onTap: canRemove ? () => _tap(qty - 1) : null,
          ),
          ClipRect(
            child: SizedBox(
              width: 34,
              child: AnimatedSwitcher(
                duration: motionOf(context, AppMotion.quick),
                transitionBuilder: (child, animation) {
                  final slide = Tween<Offset>(
                    begin: Offset(0, goingUp ? 0.55 : -0.55),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(
                      parent: animation, curve: AppMotion.curve));
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: slide, child: child),
                  );
                },
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.hardEdge,
                  children: [...previous, if (current != null) current],
                ),
                child: Text(
                  '$qty',
                  key: ValueKey(qty),
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontFamilyFallback: const ['NotoSansTelugu'],
                    color: fg,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    height: 1.0,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
          _StepperButton(
            icon: Icons.add_rounded,
            label: 'Increase quantity',
            color: qty >= 99 ? icon.withValues(alpha: 0.35) : icon,
            onTap: qty >= 99 ? null : () => _tap(qty + 1),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  const _StepperButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 48,
          height: 46,
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }
}
