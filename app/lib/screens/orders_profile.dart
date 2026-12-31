import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../controllers/app_controller.dart';
import '../i18n/app_strings.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatOrderDate(DateTime d) {
  var hour = d.hour % 12;
  if (hour == 0) hour = 12;
  final ampm = d.hour < 12 ? 'AM' : 'PM';
  final min = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]} ${d.year}, $hour:$min $ampm';
}

String _shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

// ---------------------------------------------------------------------------
// Orders list
// ---------------------------------------------------------------------------

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _filter = 'all';
  Timer? _autoRefresh;
  Worker? _tabWorker;

  @override
  void initState() {
    super.initState();
    final controller = Get.find<AppController>();
    // Auto-refresh when Orders opens, whenever the Orders tab is
    // selected again, and every 20 seconds while it is visible.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => controller.refreshAllOrders(),
    );
    _tabWorker = ever<int>(controller.tabIndex, (tab) {
      if (tab == 3) controller.refreshAllOrders();
    });
    _autoRefresh = Timer.periodic(const Duration(seconds: 20), (_) {
      if (controller.tabIndex.value == 3) controller.refreshAllOrders();
    });
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    _tabWorker?.dispose();
    super.dispose();
  }

  static const _filters = [
    ('all', 'All', Icons.list_rounded),
    ('new', 'New', Icons.fiber_new_rounded),
    ('progress', 'In progress', Icons.inventory_2_rounded),
    ('delivered', 'Delivered', Icons.home_rounded),
    ('withdrawn', 'Withdrawn', Icons.cancel_rounded),
  ];

  bool _matches(Order o, String f) {
    final s = o.serverOrderStatus;
    final withdrawn = s == 'cancelled' || o.status == 'Withdrawn';
    return switch (f) {
      'new' => !withdrawn && (s == null || s == 'placed'),
      'progress' =>
        s == 'confirmed' || s == 'packing' || s == 'out_for_delivery',
      'delivered' => s == 'delivered',
      'withdrawn' => withdrawn,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return SafeArea(
      child: Obx(() {
        if (controller.orders.isEmpty) {
          return Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.xl,
                  AppSpace.page,
                  0,
                ),
                child: SectionHeader(eyebrow: 'Orders', title: 'Your orders'),
              ),
              Expanded(
                child: EmptyStateView(
                  art: EmptyArt.orders,
                  title: 'No orders yet',
                  message: 'Orders you place are saved here. We confirm every order.',
                  actionLabel: 'Browse products',
                  onAction: () => controller.tabIndex.value = 0,
                ),
              ),
            ],
          );
        }
        final visible = controller.orders
            .where((o) => _matches(o, _filter))
            .toList();
        return RefreshIndicator(
          onRefresh: controller.refreshAllOrders,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.xl,
              AppSpace.page,
              AppSpace.xxl,
            ),
            children: [
              const SectionHeader(
                eyebrow: 'Orders',
                title: 'Your orders',
                subtitle:
                    'Status updates automatically. Pull down to refresh now.',
              ),
              const SizedBox(height: AppSpace.md),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final f in _filters)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Icon(
                            f.$3,
                            size: 19,
                            color: _filter == f.$1
                                ? Colors.white
                                : AppColors.blueDark,
                          ),
                          label: Text(
                            '${f.$2} (${controller.orders.where((o) => _matches(o, f.$1)).length})',
                          ),
                          selected: _filter == f.$1,
                          onSelected: (_) => setState(() => _filter = f.$1),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              if (visible.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(AppSpace.xl),
                  child: Text(
                    'No orders in this list.',
                    textAlign: TextAlign.center,
                    style: AppText.bodyMuted,
                  ),
                )
              else
                for (var i = 0; i < visible.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.md),
                    child: FadeSlideIn(
                      index: i,
                      child: _OrderCard(order: visible[i]),
                    ),
                  ),
            ],
          ),
        );
      }),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Order order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final preview = order.items.take(2).toList();
    final extra = order.items.length - preview.length;
    return SurfaceCard(
      padding: EdgeInsets.zero,
      onTap: () => Navigator.of(context)
          .push(appRoute(OrderDetailScreen(orderId: order.id, initial: order))),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.id,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Text(_shortDate(order.createdAt), style: AppText.caption),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusChip(status: order.displayStatus),
            ),
            const SizedBox(height: AppSpace.md),
            for (final item in preview)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${item.name} (${item.packLabel}) × ${item.qty}',
                        style: AppText.bodyMuted.copyWith(
                          color: AppColors.textPrimary,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Text(
                      formatInr(item.lineTotal),
                      style: AppText.caption.copyWith(
                        color: AppColors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            if (extra > 0)
              Text(
                '+ $extra more item${extra == 1 ? '' : 's'}',
                style: AppText.caption,
              ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpace.md),
              child: Divider(),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.paymentMethod.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
                ),
                Text(
                  formatInr(order.total),
                  style: AppText.price.copyWith(fontSize: 17),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            _OrderTimeline(order: order),
            const SizedBox(height: AppSpace.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final skipped = controller.reorder(order);
                      HapticFeedback.selectionClick();
                      controller.tabIndex.value = 2;
                      showAppSnack(
                        context,
                        skipped == 0
                            ? 'Items added to cart at current prices'
                            : 'Added available items; $skipped no longer sold',
                      );
                    },
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: const Text('Reorder'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      appRoute(
                        OrderDetailScreen(orderId: order.id, initial: order),
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('View details'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal, honest three-step summary used on order cards.
class _OrderTimeline extends StatelessWidget {
  final Order order;
  const _OrderTimeline({required this.order});

  @override
  Widget build(BuildContext context) {
    final server = order.serverOrderStatus ?? '';
    final confirmed = [
      'confirmed',
      'packing',
      'out_for_delivery',
      'delivered',
    ].contains(server);
    final packing = [
      'packing',
      'out_for_delivery',
      'delivered',
    ].contains(server);
    final delivered = server == 'delivered';
    final steps = [
      (Icons.receipt_long_outlined, 'New', true),
      (Icons.verified_outlined, 'Confirmed', confirmed),
      (Icons.inventory_2_outlined, 'Packing', packing),
      (Icons.home_outlined, 'Delivered', delivered),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(top: 15, left: 4, right: 4),
                decoration: BoxDecoration(
                  color: steps[i].$3
                      ? AppColors.blue
                      : AppColors.hairlineStrong,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          SizedBox(
            width: 62,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: steps[i].$3 ? AppColors.blue : AppColors.ice,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: steps[i].$3
                          ? AppColors.blue
                          : AppColors.hairlineStrong,
                    ),
                  ),
                  child: Icon(
                    steps[i].$1,
                    size: 16,
                    color: steps[i].$3
                        ? AppColors.onDark
                        : AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  steps[i].$2,
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(
                    fontSize: 11,
                    color: steps[i].$3
                        ? AppColors.blueDeep
                        : AppColors.textTertiary,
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

// ---------------------------------------------------------------------------
// Order detail
// ---------------------------------------------------------------------------

class OrderDetailScreen extends StatefulWidget {
  final String orderId;
  final Order initial;
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    required this.initial,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  bool _refreshing = false;

  Order _latest(AppController controller) {
    for (final o in controller.orders) {
      if (o.id == widget.orderId) return o;
    }
    return widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Scaffold(
      backgroundColor: AppColors.ice,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Order details'),
      ),
      body: Obx(() {
        final order = _latest(controller);
        final server = order.serverOrderStatus ?? '';
        final confirmed = [
          'confirmed',
          'packing',
          'out_for_delivery',
          'delivered',
        ].contains(server);
        final packed = [
          'packing',
          'out_for_delivery',
          'delivered',
        ].contains(server);
        final delivered = server == 'delivered';
        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.md,
            AppSpace.page,
            AppSpace.xxxl,
          ),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(order.id, style: AppText.title.copyWith(fontSize: 20)),
                const SizedBox(height: 4),
                Text(formatOrderDate(order.createdAt), style: AppText.caption),
                const SizedBox(height: AppSpace.sm),
                StatusChip(status: order.displayStatus),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Order journey', style: AppText.label),
                      ),
                      if (controller.supabaseConfigured)
                        TextButton.icon(
                          onPressed: _refreshing
                              ? null
                              : () async {
                                  setState(() => _refreshing = true);
                                  final ok = await controller
                                      .refreshOrderStatus(order);
                                  if (!context.mounted) return;
                                  setState(() => _refreshing = false);
                                  showAppSnack(
                                    context,
                                    ok ? 'Status updated' : 'Could not reach the server — showing the saved status',
                                  );
                                },
                          icon: _refreshing
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('Refresh'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  _JourneyStep(
                    title: 'Order placed',
                    subtitle: formatOrderDate(order.createdAt),
                    done: true,
                    last: false,
                  ),
                  _JourneyStep(
                    title: confirmed
                        ? 'Confirmed by us'
                        : 'We will confirm your order',
                    subtitle: confirmed
                        ? 'Confirmed by the company'
                        : 'We check your order and confirm it with you.',
                    done: confirmed,
                    last: false,
                  ),
                  _JourneyStep(
                    title: packed ? 'Packed' : 'Packed for delivery',
                    subtitle: packed
                        ? 'Your order is packed'
                        : 'Packed once we confirm the order.',
                    done: packed,
                    last: false,
                  ),
                  _JourneyStep(
                    title: delivered ? 'Delivered' : 'Delivered to you',
                    subtitle: delivered
                        ? 'Handed over at your address'
                        : 'Only marked when it has actually happened.',
                    done: delivered,
                    last: true,
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const Text(
                    'Only steps that have actually happened are marked.',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Items', style: AppText.label),
                  const SizedBox(height: AppSpace.md),
                  for (final item in order.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              '${item.name} (${item.packLabel}) × ${item.qty}',
                              style: AppText.body.copyWith(fontSize: 14),
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Text(
                            formatInr(item.lineTotal),
                            style: AppText.bodyStrong.copyWith(
                              fontSize: 14,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
                    child: Divider(),
                  ),
                  _billRow('Subtotal', formatInr(order.subtotal)),
                  const SizedBox(height: AppSpace.sm),
                  _billRow(
                    'Delivery',
                    order.deliveryFee == 0
                        ? 'FREE'
                        : formatInr(order.deliveryFee),
                    valueColor: order.deliveryFee == 0
                        ? AppColors.success
                        : null,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                    child: Divider(),
                  ),
                  _billRow('Total', formatInr(order.total), bold: true),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Delivery address', style: AppText.label),
                  const SizedBox(height: AppSpace.sm),
                  Text(order.customer.name, style: AppText.bodyStrong),
                  const SizedBox(height: 2),
                  Text(order.customer.phone, style: AppText.bodyMuted),
                  const SizedBox(height: 2),
                  Text(order.customer.address, style: AppText.bodyMuted),
                  if (order.customer.landmark.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Landmark: ${order.customer.landmark}',
                      style: AppText.bodyMuted,
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    'Pincode: ${order.customer.pincode}',
                    style: AppText.bodyMuted,
                  ),
                  if (order.note.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpace.sm),
                    Text('Note: ${order.note}', style: AppText.caption),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Payment', style: AppText.label),
                  const SizedBox(height: AppSpace.sm),
                  _billRow('Method', order.paymentMethod.label),
                  if (order.utr != null) ...[
                    const SizedBox(height: AppSpace.sm),
                    _billRow('UTR', order.utr!),
                  ],
                  const SizedBox(height: AppSpace.md),
                  Text(
                    order.paymentMethod == PaymentMethod.upi
                        ? (order.serverPaymentStatus == 'verified'
                              ? 'Payment verified by the company.'
                              : 'Payment verification pending — we check your payment screenshot, then confirm. The app never marks a payment as done by itself.')
                        : 'Pay cash when your order arrives.',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  order.isServerSaved
                      ? Icons.cloud_done_outlined
                      : Icons.phone_android_outlined,
                  size: 18,
                  color: AppColors.blueDark,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    order.isServerSaved
                        ? 'Saved in the Mahidhara Farms system${order.serverOrderStatus != null ? ' · ${orderStatusLabel(order.serverOrderStatus)}' : ''}'
                        : 'Saved on this phone. Please call customer support so we can confirm it.',
                    style: AppText.caption.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xl),
            const SizedBox(height: AppSpace.md),
            WithdrawOrderButton(order: order),
            const SizedBox(height: AppSpace.md),
            OutlinedButton.icon(
              onPressed: () {
                final skipped = controller.reorder(order);
                HapticFeedback.selectionClick();
                showAppSnack(
                  context,
                  skipped == 0
                      ? 'Items added to cart at current prices'
                      : 'Added available items; $skipped no longer sold',
                );
                controller.tabIndex.value = 2;
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              icon: const Icon(Icons.replay_rounded, size: 19),
              label: const Text('Reorder these items'),
            ),
          ],
        );
      }),
    );
  }

  Widget _billRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: bold ? AppText.label : AppText.bodyMuted),
        ),
        Text(
          value,
          style: bold
              ? AppText.price.copyWith(fontSize: 19)
              : AppText.bodyStrong.copyWith(
                  color: valueColor ?? AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
        ),
      ],
    );
  }
}

class _JourneyStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool done;
  final bool last;
  const _JourneyStep({
    required this.title,
    required this.subtitle,
    required this.done,
    required this.last,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: done ? AppColors.blue : AppColors.ice,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: done ? AppColors.blue : AppColors.hairlineStrong,
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    done ? Icons.check_rounded : Icons.circle_outlined,
                    size: 13,
                    color: done ? AppColors.onDark : AppColors.textTertiary,
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 1.6,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: done ? AppColors.sky : AppColors.hairlineStrong,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.label.copyWith(
                      color: done
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppText.caption),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Profile
// ---------------------------------------------------------------------------

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _pincode;
  late final TextEditingController _landmark;
  bool _saving = false;
  Worker? _profileWorker;

  @override
  void initState() {
    super.initState();
    final controller = Get.find<AppController>();
    final p = controller.profile.value;
    _name = TextEditingController(text: p.name);
    _phone = TextEditingController(text: p.phone);
    _address = TextEditingController(text: p.address);
    _pincode = TextEditingController(text: p.pincode);
    _landmark = TextEditingController(text: p.landmark);
    // F7: checkout edits must reach this tab; never show stale data.
    _profileWorker = ever(controller.profile, (CustomerProfile v) {
      if (!mounted) return;
      _name.text = v.name;
      _phone.text = v.phone;
      _address.text = v.address;
      _pincode.text = v.pincode;
      _landmark.text = v.landmark;
    });
  }

  @override
  void dispose() {
    _profileWorker?.dispose();
    for (final c in [_name, _phone, _address, _pincode, _landmark]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    FocusScope.of(context).unfocus();
    await Get.find<AppController>().saveProfile(
      CustomerProfile(
        name: _name.text.trim(),
        phone: Validators.normalizePhone(_phone.text),
        address: _address.text.trim(),
        pincode: _pincode.text.trim(),
        landmark: _landmark.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    HapticFeedback.selectionClick();
    showAppSnack(context, 'Details saved on this phone');
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return SafeArea(
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.xl,
            AppSpace.page,
            AppSpace.xxxl,
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.xl),
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                boxShadow: AppShadows.raised,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const LeafLogo(height: 24, light: true),
                  const SizedBox(height: AppSpace.lg),
                  Text(
                    'Seed to plate,\nfarmer to home.',
                    style: AppText.title.copyWith(
                      color: AppColors.onDark,
                      fontSize: 24,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const Text(
                    'Mahidhara Farmers Producer Company Limited · Hyderabad',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontFamilyFallback: ['NotoSansTelugu'],
                      color: AppColors.onDarkMuted,
                      fontSize: 12.5,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            _CatalogueCard(controller: controller),
            const SizedBox(height: AppSpace.lg),
            // Language dropdown: English (default) / Telugu / Hindi.
            Obx(
              () => Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.lg,
                  vertical: AppSpace.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      color: AppColors.blueDark,
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Text(
                        controller.tr('choose_language'),
                        style: AppText.body.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    DropdownButton<String>(
                      value: controller.language.value,
                      underline: const SizedBox.shrink(),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      items: [
                        for (final lang in AppStrings.languages)
                          DropdownMenuItem(
                            value: lang,
                            child: Text(AppStrings.languageNames[lang]!),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) controller.setLanguage(v);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
            const SectionHeader(
              eyebrow: 'Saved on this phone',
              title: 'My details & address',
              subtitle: 'Used to fill checkout quickly.',
            ),
            const SizedBox(height: AppSpace.md),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Your name',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: Validators.name,
            ),
            const SizedBox(height: AppSpace.md),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: Validators.phone,
            ),
            const SizedBox(height: AppSpace.md),
            TextFormField(
              controller: _address,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Full address',
                prefixIcon: Icon(Icons.home_outlined),
              ),
              validator: Validators.address,
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _pincode,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Pincode',
                      prefixIcon: Icon(Icons.pin_drop_outlined),
                      counterText: '',
                    ),
                    validator: Validators.pincode,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: TextFormField(
                    controller: _landmark,
                    decoration: const InputDecoration(
                      labelText: 'Landmark',
                      prefixIcon: Icon(Icons.flag_outlined),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            PressScale(
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.onDark,
                        ),
                      )
                    : const Text('Save details'),
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
            const SectionHeader(
              eyebrow: 'Help & more',
              title: 'We are here to help.',
            ),
            const SizedBox(height: AppSpace.md),
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _tile(
                    Icons.star_outline_rounded,
                    'Feedback',
                    'Rate your experience',
                    () =>
                        Navigator.of(context)
                            .push(appRoute(const FeedbackScreen())),
                  ),
                  const Divider(height: 1, indent: 68),
                  _tile(
                    Icons.report_problem_outlined,
                    'Report an issue',
                    'Wrong item, payment or delivery problem',
                    () => Navigator.of(context).push(
                      appRoute(
                        const FeedbackScreen(
                          initialCategory: 'Report an issue',
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 68),
                  _tile(
                    Icons.help_outline_rounded,
                    'Help & FAQ',
                    'Delivery, UPI, Cash on Delivery and orders',
                    () =>
                        Navigator.of(context)
                            .push(appRoute(const HelpScreen())),
                  ),
                  const Divider(height: 1, indent: 68),
                  _tile(
                    Icons.eco_outlined,
                    'About Mahidhara Farms',
                    'Who we are and how we sell',
                    () =>
                        Navigator.of(context)
                            .push(appRoute(const AboutScreen())),
                  ),
                  const Divider(height: 1, indent: 68),
                  _tile(
                    Icons.description_outlined,
                    'Terms & Privacy',
                    'Orders, payments and your data',
                    () => Navigator.of(context).push(
                      appRoute(
                        InfoScreen(
                          title: 'Terms & Privacy',
                          body: termsBodyText(),
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 68),
                  _tile(
                    Icons.support_agent_rounded,
                    'Customer Support',
                    'Call or WhatsApp our support team',
                    () => Get.find<AppController>().tabIndex.value = 4,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            const Center(child: BrandMark(size: 36)),
            const SizedBox(height: AppSpace.sm),
            const Text(
              'App version ${AppConfig.appVersion}',
              textAlign: TextAlign.center,
              style: AppText.label,
            ),
            const SizedBox(height: 4),
            const Text(
              'Works offline for browsing and cart. UPI and WhatsApp need internet and those apps.',
              textAlign: TextAlign.center,
              style: AppText.caption,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      minTileHeight: 64,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: 4,
      ),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.iceDeep,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(icon, color: AppColors.blueDark, size: 20),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textTertiary,
      ),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
    );
  }
}

class _CatalogueCard extends StatelessWidget {
  final AppController controller;
  const _CatalogueCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final source = controller.catalogueSource.value;
      final detail = switch (source) {
        'Live catalogue' => 'Latest published prices and settings.',
        'Saved catalogue' =>
          'Saved on this phone — updates when you open the app.',
        _ => 'Bundled with the app — works without internet.',
      };
      final icon = switch (source) {
        'Live catalogue' => Icons.cloud_done_outlined,
        'Saved catalogue' => Icons.offline_pin_outlined,
        _ => Icons.inventory_2_outlined,
      };
      return SurfaceCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.iceDeep,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(icon, color: AppColors.blueDark, size: 21),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Catalogue', style: AppText.caption),
                  const SizedBox(height: 2),
                  Text(source, style: AppText.label.copyWith(fontSize: 15)),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: AppText.caption.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Feedback
// ---------------------------------------------------------------------------

class FeedbackScreen extends StatefulWidget {
  final String initialCategory;
  final int initialRating;
  final String initialMessage;
  const FeedbackScreen({
    super.key,
    this.initialCategory = 'Product quality',
    this.initialRating = 0,
    this.initialMessage = '',
  });

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const _categories = [
    'Product quality',
    'Delivery',
    'Payment',
    'App problem',
    'Report an issue',
  ];

  final _formKey = GlobalKey<FormState>();
  late final _message = TextEditingController(text: widget.initialMessage);
  final _orderId = TextEditingController();
  late String _category = widget.initialCategory;
  late int _rating = widget.initialRating;
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    _orderId.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.mediumImpact();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final entry = await Get.find<AppController>().addFeedback(
      rating: _rating,
      category: _category,
      message: _message.text.trim(),
      orderId: _orderId.text.trim(),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    await showMessageSheet(
      context,
      title: 'Send to ${AppConfig.companyName}',
      message: WhatsAppService.buildFeedbackMessage(entry),
    );
    if (mounted) {
      showAppSnack(context, 'Saved on this phone. Thank you for telling us.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ice,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Feedback & report'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.sm,
            AppSpace.page,
            AppSpace.xxl,
          ),
          children: [
            const SectionHeader(
              eyebrow: 'Feedback',
              title: 'Tell us what happened.',
              subtitle: 'Saved on this phone. You send it to us on WhatsApp.',
            ),
            const SizedBox(height: AppSpace.xl),
            const Text('Your rating (optional)', style: AppText.label),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Semantics(
                    button: true,
                    selected: _rating == i,
                    label: 'Rate $i of 5',
                    child: IconButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => _rating = i);
                      },
                      iconSize: 34,
                      icon: AnimatedScale(
                        scale: i <= _rating && !reducedMotion(context)
                            ? 1.1
                            : 1,
                        duration: motionOf(context, AppMotion.quick),
                        curve: Curves.easeOutBack,
                        child: Icon(
                          i <= _rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: i <= _rating
                              ? AppColors.warning
                              : AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ),
                if (_rating > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpace.sm),
                    child: AnimatedSwitcher(
                      duration: motionOf(context, AppMotion.quick),
                      child: Text(
                        '$_rating/5',
                        key: ValueKey(_rating),
                        style: AppText.label,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            const Text('What is this about?', style: AppText.label),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                for (final cat in _categories)
                  _ChoicePill(
                    label: cat,
                    selected: _category == cat,
                    onTap: () => setState(() => _category = cat),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            TextFormField(
              controller: _orderId,
              decoration: const InputDecoration(
                labelText: 'Order ID (optional)',
                hintText: 'MF-20261220-0001',
                prefixIcon: Icon(Icons.receipt_long_outlined),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            TextFormField(
              controller: _message,
              maxLines: 5,
              minLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Your message',
                hintText: 'What was good? What went wrong?',
                alignLabelWithHint: true,
              ),
              validator: (v) => (v ?? '').trim().length < 5
                  ? 'Please write a few words'
                  : null,
            ),
            const SizedBox(height: AppSpace.xl),
            PressScale(
              child: FilledButton.icon(
                onPressed: _sending ? null : _submit,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.onDark,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 19),
                label: Text(_sending ? 'Saving…' : 'Save & send on WhatsApp'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: motionOf(context, AppMotion.quick),
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.paper,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? AppColors.ink : AppColors.hairlineStrong,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppText.label.copyWith(
                  fontSize: 13.5,
                  color: selected ? AppColors.onDark : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Info, Help, About
// ---------------------------------------------------------------------------

class InfoScreen extends StatelessWidget {
  final String title;
  final String body;
  const InfoScreen({super.key, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ice,
      appBar: AppBar(leading: const AppBackButton(), title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.md,
          AppSpace.page,
          AppSpace.xxxl,
        ),
        children: [
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrandMark(size: 40),
                const SizedBox(height: AppSpace.lg),
                Text(title, style: AppText.title),
                const SizedBox(height: AppSpace.md),
                Text(body, style: AppText.body),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          const Text(
            'Questions? Write to ${AppConfig.email}',
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final faqs = <(String, String)>[
      (
        'How do I place an order?',
        'Browse or search for a product, choose a pack size, add it to your cart and go to checkout. Enter your name, mobile number and address, choose UPI or Cash on Delivery, and place the order. Your order is saved and we confirm it. You can withdraw it from the Orders tab before packing starts.',
      ),
      (
        'What does delivery cost?',
        'Delivery is FREE. There is no minimum order.',
      ),
      (
        'How does UPI payment work?',
        'The app shows a QR code with the exact amount and your Order ID as the payment note, and a button that opens your UPI app. After paying, attach your payment screenshot. Your order stays “Payment Verification Pending” until our team checks it and confirms your order. The app never marks a payment as done by itself.',
      ),
      (
        'Can I pay cash?',
        'Yes. Choose Cash on Delivery at checkout. You pay cash when the order arrives. Delivery is FREE.',
      ),
      (
        'Where is my order?',
        'Open the Orders tab. You will see only the steps that have actually happened — order placed, confirmed by us, packed, out for delivery, delivered. There is no live tracking. For any help, use the Support tab.',
      ),
      (
        'Do I need an account?',
        'No. Checkout is guest-only — there is no login or OTP. Your cart, saved details and order history stay on this phone and are not synced across phones.',
      ),
      (
        'Where do you deliver?',
        '${AppConfig.deliveryAreas}. If you are unsure, ask us on WhatsApp before ordering.',
      ),
      (
        'Why can’t I open WhatsApp from the app?',
        'WhatsApp may not be installed on this phone. You can always call the support numbers shown in the Support tab.',
      ),
      (
        'How do I change my saved address?',
        'Go to Profile → My details & address, edit the fields and tap Save details. The new details are used at checkout next time.',
      ),
      (
        'How do I contact the company?',
        '${AppConfig.legalName}\n${AppConfig.companyAddress}\n${AppConfig.supportTimings}\n${AppConfig.email}\n${AppConfig.website}',
      ),
    ];
    return Scaffold(
      backgroundColor: AppColors.ice,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Help & FAQ'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.md,
          AppSpace.page,
          AppSpace.xxxl,
        ),
        children: [
          const SectionHeader(
            eyebrow: 'Help',
            title: 'Questions, answered plainly.',
            subtitle: 'Everything here reflects how the app actually works.',
          ),
          const SizedBox(height: AppSpace.lg),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < faqs.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg,
                      vertical: 2,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.lg,
                    ),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    iconColor: AppColors.blueDark,
                    collapsedIconColor: AppColors.textTertiary,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(faqs[i].$1, style: AppText.label),
                    children: [Text(faqs[i].$2, style: AppText.bodyMuted)],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const facts = [
      ('2019', 'Selling since'),
      ('360', 'Farmers'),
      ('Hyderabad', 'Home'),
    ];
    return Scaffold(
      backgroundColor: AppColors.ice,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('About'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.sm,
          AppSpace.page,
          AppSpace.xxxl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.xl),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              boxShadow: AppShadows.raised,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LeafLogo(height: 24, light: true),
                const SizedBox(height: AppSpace.xl),
                Text(
                  'Seed to plate.',
                  style: AppText.display.copyWith(color: AppColors.onDark),
                ),
                const SizedBox(height: AppSpace.sm),
                const Text(
                  'Mahidhara Farmers Producer Company Limited (MFPCL), Hyderabad.',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontFamilyFallback: ['NotoSansTelugu'],
                    color: AppColors.onDarkMuted,
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              for (var i = 0; i < facts.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.md,
                      vertical: AppSpace.lg,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            facts[i].$1,
                            style: AppText.title.copyWith(fontSize: 20),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(facts[i].$2, style: AppText.caption),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          const SurfaceCard(
            padding: EdgeInsets.all(AppSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mahidhara Farmers Producer Company Limited is a farmer producer company in Hyderabad. Since 2019, a group of 360 farmers has sold directly to consumers, eliminating middlemen — seed to plate.',
                  style: AppText.body,
                ),
                SizedBox(height: AppSpace.md),
                Text(
                  'We sell cold-pressed oils and natural products: unadulterated, colour-free and chemical-free. Our range is Groundnut, Safflower, Sesame and Sunflower cold-pressed oils, two oil combos, Pallilu (raw peanuts), Karampodi (chilli powder) and Biyyam (rice).',
                  style: AppText.body,
                ),
                SizedBox(height: AppSpace.md),
                Text(
                  'Orders are placed in this app and we confirm every order. You can pay by UPI or Cash on Delivery. Delivery is FREE.',
                  style: AppText.body,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Reach us', style: AppText.label),
                const SizedBox(height: AppSpace.md),
                _contactRow(
                  Icons.location_on_outlined,
                  AppConfig.companyAddress,
                ),
                _contactRow(Icons.schedule_outlined, AppConfig.supportTimings),
                _contactRow(Icons.mail_outline_rounded, AppConfig.email),
                _contactRow(Icons.language_rounded, AppConfig.website),
                _contactRow(
                  Icons.local_shipping_outlined,
                  AppConfig.deliveryAreas,
                ),
                _contactRow(Icons.verified_outlined, AppConfig.fssaiLicence),
                const SizedBox(height: AppSpace.sm),
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = Uri.parse('https://${AppConfig.website}');
                    try {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (_) {
                      if (context.mounted) {
                        showAppSnack(
                          context,
                          'Could not open ${AppConfig.website}',
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.public_rounded, size: 18),
                  label: const Text('Open ${AppConfig.website}'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.blueDark),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(text, style: AppText.bodyMuted)),
        ],
      ),
    );
  }
}

/// About page text (kept as a single plain-text source for sharing/tests).
String aboutBodyText() =>
    '${AppConfig.legalName} — since 2019, a group of 360 farmers '
    'selling directly to consumers, eliminating middlemen. '
    'Seed to plate: cold-pressed oils and natural products, '
    'unadulterated, colour-free and chemical-free.\n\n'
    'Order in the app and pay by UPI or Cash on Delivery. We confirm '
    'every order. For help, call or WhatsApp customer support.\n\n'
    '${AppConfig.companyAddress}\n'
    '${AppConfig.supportTimings}\n'
    '${AppConfig.email}\n'
    '${AppConfig.website}\n'
    '${AppConfig.deliveryAreas}\n'
    '${AppConfig.fssaiLicence}';

/// Terms & privacy text (single source; final legal text to be added
/// by the company before launch).
String termsBodyText() =>
    'Orders: an order is confirmed only after the company confirms it. '
    'UPI payments are verified against the payment screenshot shared by '
    'the customer; until then the payment status stays "Payment '
    'Verification Pending".\n\n'
    'Delivery: FREE. Cash on '
    'Delivery orders are paid when the order arrives.\n\n'
    'Privacy: your name, phone, address and orders are stored on your '
    'phone and shared with the company system when you place an order.';
