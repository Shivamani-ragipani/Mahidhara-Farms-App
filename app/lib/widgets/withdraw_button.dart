import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'surfaces.dart';

/// "Withdraw this order" — customer cancels their own order while it
/// is still placed/confirmed. Clear confirmation first; the order is
/// marked withdrawn only after the server confirms.
class WithdrawOrderButton extends StatefulWidget {
  final Order order;
  const WithdrawOrderButton({super.key, required this.order});

  @override
  State<WithdrawOrderButton> createState() => _WithdrawOrderButtonState();
}

class _WithdrawOrderButtonState extends State<WithdrawOrderButton> {
  bool _busy = false;

  Future<void> _withdraw() async {
    final controller = Get.find<AppController>();
    // Always act on the latest copy of the order.
    final order = controller.orders.firstWhere(
      (o) => o.id == widget.order.id,
      orElse: () => widget.order,
    );
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Withdraw this order?'),
        content: Text(
          'Order ${order.id} will be cancelled.\n\n'
          '${order.paymentMethod == PaymentMethod.upi ? 'If you already paid by UPI, please call customer support for your refund.' : 'You do not need to pay anything.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No, keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.onDark),
            child: const Text('Yes, withdraw'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    final error = await controller.withdrawOrder(order);
    if (!mounted) return;
    setState(() => _busy = false);
    HapticFeedback.mediumImpact();
    showAppSnack(
      context,
      error ?? 'Order withdrawn. It is cancelled now.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Obx(() {
      final order = controller.orders.firstWhere(
        (o) => o.id == widget.order.id,
        orElse: () => widget.order,
      );
      if (!controller.canWithdraw(order)) {
        return const SizedBox.shrink();
      }
      return OutlinedButton.icon(
        onPressed: _busy ? null : _withdraw,
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2))
            : const Icon(Icons.cancel_outlined, size: 20),
        label: Text(_busy ? 'Withdrawing…' : 'Withdraw this order'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          minimumSize: const Size.fromHeight(54),
        ),
      );
    });
  }
}
