import 'dart:async';
import 'dart:typed_data';

/// Mahidhara Ops — separate app (flavor `ops`, com.mahidharafarms.ops).
/// Build: flutter build apk --release --flavor ops -t lib/main_ops.dart
/// Login: email + password. Admin sees Admin panel, operations (staff)
/// sees Operations panel. Role comes from public.admin_users.
///
/// Designed for a non-IT operations person: plain full words (never
/// "COD"), one big clear next-step button on every order, filters with
/// counts, search by customer/phone/order, and every action closes
/// the detail, refreshes the list and shows a success message.
import 'package:flutter/material.dart';
import 'package:excel/excel.dart' as xl;
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'services/services.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );
  runApp(const OpsApp());
}

class OpsApp extends StatelessWidget {
  const OpsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Mahidhara Ops',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const OpsHome(),
      );
}

String friendly(Object e) {
  final s = e.toString();
  if (s.contains('PAYMENT_NOT_VERIFIED')) {
    return 'Verify the UPI payment first, then confirm the order.';
  }
  if (s.contains('STALE_STATUS')) {
    return 'This order was just updated. The list is refreshed — please check again.';
  }
  if (s.contains('INVALID_TRANSITION')) {
    return 'That step is not allowed yet. Follow the order steps in order.';
  }
  if (s.contains('NOT_AUTHORISED')) {
    return 'Your account does not have permission for this.';
  }
  if (s.contains('REASON_REQUIRED')) return 'Please give a reason.';
  if (s.contains('INVALID_NAME')) return 'Enter customer name.';
  if (s.contains('INVALID_PHONE'))
    return 'Enter correct 10-digit mobile number.';
  if (s.contains('INVALID_ADDRESS')) return 'Enter full address.';
  if (s.contains('INVALID_PINCODE')) return 'Enter correct 6-digit pincode.';
  if (s.contains('CART_EMPTY')) return 'Add at least one product.';
  if (s.contains('ITEM_UNAVAILABLE')) return 'One product is not available.';
  if (s.contains('ops_create_manual_order')) {
    return 'Manual entry is not switched on yet. Run migration 008 COMPLETE in Supabase.';
  }
  if (s.contains('Invalid login credentials')) {
    return 'Wrong email or password. Please check and try again.';
  }
  if (s.contains('Email logins are disabled')) {
    return 'Email login is disabled in Supabase. Enable Email provider.';
  }
  return 'Something went wrong. Please try again.';
}

class OpsHome extends StatefulWidget {
  const OpsHome({super.key});
  @override
  State<OpsHome> createState() => _OpsHomeState();
}

class _OpsHomeState extends State<OpsHome> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _search = TextEditingController();
  List<Map<String, dynamic>> _orders = [];
  String? _role;
  String? _error;
  bool _busy = false; // sign-in
  bool _showPassword = false;
  String? _busyOrderId; // order action in progress (blocks double-tap)
  int _tab = 0;
  String _filter = 'all';
  String _query = '';
  Timer? _autoRefresh;

  SupabaseClient get _db => Supabase.instance.client;
  bool get _signedIn => _db.auth.currentSession != null;
  bool get _isAdmin => _role == 'admin';

  @override
  void initState() {
    super.initState();
    if (_signedIn) _afterLogin();
    // Auto-refresh orders every 20 seconds while signed in, so new,
    // cancelled and updated orders appear without manual refresh.
    _autoRefresh = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_signedIn && _role != null && _busyOrderId == null) _load();
    });
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    _email.dispose();
    _password.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _afterLogin() async {
    final uid = _db.auth.currentUser?.id;
    final row = await _db
        .from('admin_users')
        .select('role')
        .eq('user_id', uid ?? '')
        .maybeSingle();
    if (row == null) {
      await _db.auth.signOut();
      if (mounted) {
        setState(
          () => _error =
              'This account is not added as admin or operations. Ask admin to add you.',
        );
      }
      return;
    }
    if (mounted) setState(() => _role = row['role'] as String? ?? 'staff');
    await _load();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _db.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      await _afterLogin();
    } catch (e) {
      setState(() => _error = friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() async {
    try {
      // Items embedded so every card shows what was ordered.
      final rows = await _db
          .from('orders')
          .select(
            '*, order_items(product_name_snapshot, pack_label_snapshot, quantity, line_total_paise), payments(proof_path, utr)',
          )
          .order('created_at', ascending: false)
          .limit(300);
      if (mounted) {
        setState(() {
          _orders = List<Map<String, dynamic>>.from(rows);
          _error = null;
        });
      }
    } catch (_) {
      try {
        final rows = await _db
            .from('orders')
            .select()
            .order('created_at', ascending: false)
            .limit(300);
        if (mounted) {
          setState(() => _orders = List<Map<String, dynamic>>.from(rows));
        }
      } catch (e) {
        if (mounted) setState(() => _error = friendly(e));
      }
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColors.error : AppColors.blueDark,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  /// Runs one order action. On success: refresh list, show success,
  /// return true (caller closes the detail sheet). Double-taps are
  /// blocked while saving, so the same step can never fire twice.
  Future<bool> _perform(
    Map<String, dynamic> o,
    Future<void> Function() fn,
    String done,
  ) async {
    if (_busyOrderId != null) return false;
    setState(() => _busyOrderId = o['id'].toString());
    try {
      await fn();
      // Reflect immediately, then confirm with fresh server data.
      if (mounted) setState(() {});
      await _load();
      if (mounted) setState(() {});
      _snack('$done · ${o['order_code']}');
      return true;
    } catch (e) {
      await _load(); // list is fresh even when the step was stale
      _snack(friendly(e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  Future<bool> _setStatus(Map<String, dynamic> o, String next, String done) =>
      _perform(
        o,
        () => _db.rpc(
          'ops_set_order_status',
          params: {
            'p_order_id': o['id'],
            'p_expected': o['order_status'],
            'p_new': next,
          },
        ),
        done,
      );

  /// The one next step for this order: (label, icon, action).
  (String, IconData, Future<bool> Function())? _nextStep(
    Map<String, dynamic> o,
  ) {
    final status = o['order_status'] as String;
    final method = o['payment_method'] as String;
    final pay = o['payment_status'] as String;
    if (status == 'placed' && method == 'upi' && pay != 'verified') {
      return (
        'Verify payment',
        Icons.verified_rounded,
        () => _perform(
              o,
              () => _db.rpc(
                'ops_verify_payment',
                params: {'p_order_id': o['id'], 'p_verified': true},
              ),
              'Payment verified',
            ),
      );
    }
    return switch (status) {
      'placed' => (
          'Confirm order',
          Icons.check_circle_rounded,
          () => _setStatus(o, 'confirmed', 'Order confirmed'),
        ),
      'confirmed' => (
          'Start packing',
          Icons.inventory_2_rounded,
          () => _setStatus(o, 'packing', 'Packing started'),
        ),
      'packing' => (
          'Delivered',
          Icons.home_rounded,
          () => _setStatus(o, 'delivered', 'Order delivered'),
        ),
      // Legacy orders only: 'Out for delivery' step is removed.
      'out_for_delivery' => (
          'Delivered',
          Icons.home_rounded,
          () => _setStatus(o, 'delivered', 'Order delivered'),
        ),
      'delivered' when method == 'cod' && pay != 'collected' => (
          'Cash collected',
          Icons.payments_rounded,
          () => _perform(
                o,
                () =>
                    _db.rpc('ops_collect_cod', params: {'p_order_id': o['id']}),
                'Cash collected',
              ),
        ),
      _ => null,
    };
  }

  Future<bool> _rejectPayment(Map<String, dynamic> o) => _perform(
        o,
        () => _db.rpc(
          'ops_verify_payment',
          params: {
            'p_order_id': o['id'],
            'p_verified': false,
            'p_reason': 'Payment not matched',
          },
        ),
        'Payment rejected',
      );

  Future<bool> _confirmCancel(Map<String, dynamic> o) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: Text(
          '${o['customer_name']} · ${o['order_code']}\nThis order will be cancelled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onDark,
            ),
            child: const Text('Yes, cancel order'),
          ),
        ],
      ),
    );
    if (yes != true) return false;
    return _setStatus(o, 'cancelled', 'Order cancelled');
  }

  // ---- plain-language labels ----
  String _statusLabel(String s) => switch (s) {
        'placed' => 'New order',
        'confirmed' => 'Confirmed',
        'packing' => 'Packing',
        'out_for_delivery' => 'Packing',
        'delivered' => 'Delivered',
        'cancelled' => 'Cancelled',
        _ => s,
      };
  IconData _statusIcon(String s) => switch (s) {
        'placed' => Icons.fiber_new_rounded,
        'confirmed' => Icons.check_circle_rounded,
        'packing' => Icons.inventory_2_rounded,
        'out_for_delivery' => Icons.local_shipping_rounded,
        'delivered' => Icons.home_rounded,
        'cancelled' => Icons.cancel_rounded,
        _ => Icons.receipt_long_rounded,
      };
  String _payLabel(Map<String, dynamic> o) =>
      o['payment_method'] == 'cod' ? 'Cash on Delivery' : 'UPI Paid Online';
  String _payStatusLabel(String s) => switch (s) {
        'pending_verification' => 'Payment to check',
        'verified' => 'Payment verified',
        'rejected' => 'Payment rejected',
        'cod_pending' => 'Cash to collect',
        'collected' => 'Cash collected',
        _ => s,
      };
  String _money(Map<String, dynamic> o) =>
      '₹${((o['total_paise'] as num) / 100).toStringAsFixed(0)}';
  String _when(Map<String, dynamic> o) {
    final d = DateTime.tryParse(o['created_at'].toString())?.toLocal();
    if (d == null) return '';
    var h = d.hour % 12;
    if (h == 0) h = 12;
    final ap = d.hour < 12 ? 'AM' : 'PM';
    return '${d.day}/${d.month}/${d.year}, $h:${d.minute.toString().padLeft(2, '0')} $ap';
  }

  List<dynamic> _items(Map<String, dynamic> o) =>
      (o['order_items'] as List?) ?? const [];
  String _itemsSummary(Map<String, dynamic> o) {
    final items = _items(o);
    if (items.isEmpty) return 'Tap Details to see items';
    return items
        .map(
          (i) =>
              '${i['product_name_snapshot']} ${i['pack_label_snapshot']} × ${i['quantity']}',
        )
        .join(', ');
  }

  bool _matchesFilter(Map<String, dynamic> o, String f) {
    final s = o['order_status'] as String;
    return switch (f) {
      'new' => s == 'placed',
      'confirmed' => s == 'confirmed',
      'packing' => s == 'packing' || s == 'out_for_delivery',
      'done' => s == 'delivered',
      'cancelled' => s == 'cancelled',
      'cash' => o['payment_method'] == 'cod' && s != 'cancelled',
      'upi' => o['payment_method'] == 'upi' && s != 'cancelled',
      _ => true,
    };
  }

  List<Map<String, dynamic>> get _visible {
    final q = _query.trim().toLowerCase();
    return _orders.where((o) {
      if (!_matchesFilter(o, _filter)) return false;
      if (q.isEmpty) return true;
      final hay =
          '${o['customer_name']} ${o['customer_phone']} ${o['order_code']}'
              .toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  // ---- order detail sheet ----
  Future<void> _detail(Map<String, dynamic> o) async {
    var order = o;
    if (_items(order).isEmpty) {
      try {
        final items =
            await _db.from('order_items').select().eq('order_id', o['id']);
        order = {...o, 'order_items': items};
      } catch (_) {}
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final status = order['order_status'].toString();
        final next = _nextStep(order);
        final busy = _busyOrderId == order['id'].toString();
        Future<void> run(Future<bool> Function() action) async {
          final ok = await action();
          if (ok && sheetContext.mounted) Navigator.pop(sheetContext);
        }

        Widget section(String title, List<Widget> children) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.blueDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...children,
                ],
              ),
            );

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Bill / receipt header
                  Center(
                    child: Column(
                      children: [
                        Image.asset(
                          'assets/images/logo_official.png',
                          height: 54,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.storefront_rounded,
                            size: 44,
                            color: AppColors.blueDark,
                          ),
                        ),
                        const Text(
                          'MAHIDHARA FARMS',
                          style: TextStyle(
                            fontFamily: 'BricolageGrotesque',
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const Text(
                          'Order Bill',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(thickness: 1.4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Order: ${order['order_code']}',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      _chip(
                        _statusIcon(status),
                        _statusLabel(status),
                        _statusColor(status),
                      ),
                    ],
                  ),
                  Text(
                    'Date: ${_when(order)}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  if (order['source'] == 'manual_phone')
                    const Text(
                      'Phone order (manual entry)',
                      style: TextStyle(
                        color: AppColors.blueDark,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  const Divider(thickness: 1.4),
                  Text(
                    order['customer_name'].toString(),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _stepsRow(status),
                  const SizedBox(height: 20),
                  section('Who ordered', [
                    Text(
                      'Phone: ${order['customer_phone']}',
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => WhatsAppService.openWhatsAppChat(
                              '91${order['customer_phone']}',
                            ),
                            icon: const Icon(Icons.chat_rounded),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'WhatsApp',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.whatsapp,
                              foregroundColor: AppColors.onDark,
                              minimumSize: const Size.fromHeight(52),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => WhatsAppService.callNumber(
                              '91${order['customer_phone']}',
                            ),
                            icon: const Icon(Icons.call_rounded),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Call customer',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ]),
                  section('Items', [
                    if (_items(order).isEmpty)
                      const Text('No items found for this order.')
                    else
                      for (final i in _items(order))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_box_outline_blank_rounded,
                                size: 20,
                                color: AppColors.blueDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${i['product_name_snapshot']} (${i['pack_label_snapshot']})',
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ),
                              Text(
                                '× ${i['quantity']}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 14),
                              SizedBox(
                                width: 76,
                                child: Text(
                                  '₹${(((i['line_total_paise'] as num?) ?? 0) / 100).toStringAsFixed(0)}',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ]),
                  section('Delivery address', [
                    Text(
                      '${order['address_line']}',
                      style: const TextStyle(fontSize: 16),
                    ),
                    if ((order['landmark'] ?? '').toString().isNotEmpty)
                      Text('Landmark: ${order['landmark']}'),
                    Text('Pincode: ${order['pincode']}'),
                    if ((order['delivery_note'] ?? '').toString().isNotEmpty)
                      Text('Note: ${order['delivery_note']}'),
                  ]),
                  section('Payment', [
                    Text(
                      '${_payLabel(order)} · '
                      '${_payStatusLabel(order['payment_status'].toString())}',
                    ),
                    const Divider(thickness: 1.4),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Delivery',
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                        const Text(
                          'FREE',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'TOTAL',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          _money(order),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    _proofViewer(order),
                  ]),
                  if (next != null)
                    FilledButton.icon(
                      onPressed: busy ? null : () => run(next.$3),
                      icon: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: AppColors.onDark,
                              ),
                            )
                          : Icon(next.$2),
                      label: Text(
                        busy ? 'Saving…' : next.$1,
                        style: const TextStyle(fontSize: 17),
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(58),
                      ),
                    ),
                  if (status == 'placed' &&
                      order['payment_method'] == 'upi' &&
                      order['payment_status'] != 'verified') ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed:
                          busy ? null : () => run(() => _rejectPayment(order)),
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Reject payment'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        minimumSize: const Size.fromHeight(52),
                      ),
                    ),
                  ],
                  if (!['delivered', 'cancelled'].contains(status)) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed:
                          busy ? null : () => run(() => _confirmCancel(order)),
                      icon: const Icon(Icons.cancel_rounded),
                      label: const Text('Cancel order'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        minimumSize: const Size.fromHeight(52),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Color _statusColor(String s) => switch (s) {
        'placed' => const Color(0xFFEF6C00),
        'confirmed' => const Color(0xFF1565C0),
        'packing' || 'out_for_delivery' => const Color(0xFF6A1B9A),
        'delivered' => const Color(0xFF2E7D32),
        'cancelled' => AppColors.error,
        _ => AppColors.blueDark,
      };

  Widget _chip(IconData icon, String label, [Color? color]) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: (color ?? AppColors.blueDark).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: (color ?? AppColors.blueDark).withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color ?? AppColors.blueDark),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: color ?? AppColors.blueDark,
              ),
            ),
          ],
        ),
      );

  Widget _stepsRow(String status) {
    const steps = [
      ('placed', 'New'),
      ('confirmed', 'Confirmed'),
      ('packing', 'Packing'),
      ('delivered', 'Delivered'),
    ];
    if (status == 'cancelled') {
      return const Row(
        children: [
          Icon(Icons.cancel_rounded, color: AppColors.error),
          SizedBox(width: 8),
          Text(
            'This order is cancelled.',
            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
    }
    final current = status == 'out_for_delivery'
        ? 2
        : steps.indexWhere((s) => s.$1 == status);
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 3,
                color: i <= current ? AppColors.blue : AppColors.hairlineStrong,
              ),
            ),
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= current ? AppColors.blue : AppColors.iceDeep,
                ),
                child: Icon(
                  i < current ? Icons.check_rounded : _statusIcon(steps[i].$1),
                  size: 16,
                  color:
                      i <= current ? AppColors.onDark : AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                steps[i].$2,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: i == current ? FontWeight.w800 : FontWeight.w600,
                  color: i == current
                      ? AppColors.blueDark
                      : AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ---- Excel export (filtered orders) ----
  Future<void> _exportExcel() async {
    final book = xl.Excel.createExcel();
    final sheet = book['Orders'];
    final head = xl.CellStyle(
      bold: true,
      fontColorHex: xl.ExcelColor.white,
      backgroundColorHex: xl.ExcelColor.fromHexString('#1B7A2E'),
      horizontalAlign: xl.HorizontalAlign.Center,
    );
    const cols = [
      'Order',
      'Date',
      'Customer',
      'Phone',
      'Address',
      'Pincode',
      'Payment',
      'Order Status',
      'Payment Status',
      'Total (Rs)',
    ];
    for (var i = 0; i < cols.length; i++) {
      final c = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
      );
      c.value = xl.TextCellValue(cols[i]);
      c.cellStyle = head;
      sheet.setColumnWidth(i, i == 4 ? 42 : 18);
    }
    var r = 1;
    for (final o in _visible) {
      final vals = [
        o['order_code'],
        o['created_at'],
        o['customer_name'],
        o['customer_phone'],
        '${o['address_line']} ${o['landmark'] ?? ''}',
        o['pincode'],
        _payLabel(o),
        _statusLabel(o['order_status'].toString()),
        _payStatusLabel(o['payment_status'].toString()),
        (o['total_paise'] as num) / 100,
      ];
      for (var i = 0; i < vals.length; i++) {
        final c = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: r),
        );
        c.value = vals[i] is num
            ? xl.DoubleCellValue((vals[i] as num).toDouble())
            : xl.TextCellValue(vals[i].toString());
        if (r.isEven) {
          c.cellStyle = xl.CellStyle(
            backgroundColorHex: xl.ExcelColor.fromHexString('#E8F5E9'),
          );
        }
      }
      r++;
    }
    final bytes = book.encode();
    if (bytes == null) return;
    await Share.shareXFiles([
      XFile.fromData(
        Uint8List.fromList(bytes),
        name: 'Mahidhara-Orders.xlsx',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ),
    ], text: 'Mahidhara Farms orders');
  }

  String? _proofPath(Map<String, dynamic> o) {
    final pays = o['payments'] as List?;
    if (pays == null || pays.isEmpty) return null;
    final path = (pays.first as Map)['proof_path']?.toString();
    return (path == null || path.isEmpty) ? null : path;
  }

  Widget _proofViewer(Map<String, dynamic> order) {
    final path = _proofPath(order);
    if (order['payment_method'] != 'upi') return const SizedBox.shrink();
    if (path == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'No payment screenshot uploaded. Ask customer on WhatsApp if needed.',
          style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700),
        ),
      );
    }
    return FutureBuilder<String>(
      future: _db.storage.from('payment-proofs').createSignedUrl(path, 3600),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
                SizedBox(width: 10),
                Text('Loading payment screenshot…'),
              ],
            ),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Could not load payment screenshot. Pull to refresh.',
              style: TextStyle(color: AppColors.error),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Payment screenshot',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  snap.data!,
                  height: 320,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      const Text('Screenshot image could not be shown.'),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Check amount and UTR, then tap Verify payment.',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------- Manual phone order entry ----------
  Future<void> _manualEntry() async {
    List<Map<String, dynamic>> products = [];
    try {
      final rows = await _db
          .from('products')
          .select(
            'slug,name,is_active,product_variants(pack_label,price_paise,is_active)',
          )
          .eq('is_active', true)
          .order('name');
      products = (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((e) => e['slug'] != 'biyyam_rice')
          .toList();
    } catch (_) {}
    if (!mounted) return;
    if (products.isEmpty) {
      _snack('Products could not load. Check internet and try again.');
      return;
    }
    final name = TextEditingController();
    final phone = TextEditingController();
    final address = TextEditingController();
    final pincode = TextEditingController();
    final note = TextEditingController();
    final qty = <String, int>{}; // slug|pack -> qty
    var payment = 'upi_paid';
    var saving = false;

    String money(int paise) =>
        '₹${(paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2)}';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) {
          int totalPaise() {
            var sum = 0;
            for (final prod in products) {
              for (final v in (prod['product_variants'] as List? ?? [])) {
                final key = '${prod['slug']}|${v['pack_label']}';
                sum += (qty[key] ?? 0) * ((v['price_paise'] as num).toInt());
              }
            }
            return sum;
          }

          Widget field(
            TextEditingController c,
            String label,
            IconData icon, {
            TextInputType? type,
            int lines = 1,
          }) =>
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: c,
                  keyboardType: type,
                  maxLines: lines,
                  style: const TextStyle(fontSize: 17),
                  decoration: InputDecoration(
                    labelText: label,
                    prefixIcon: Icon(icon),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              );

          Widget payChoice(String value, String label, IconData icon) =>
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    avatar: Icon(
                      icon,
                      size: 20,
                      color: payment == value
                          ? AppColors.onDark
                          : AppColors.blueDark,
                    ),
                    label: Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color:
                            payment == value ? AppColors.onDark : AppColors.ink,
                      ),
                    ),
                    selected: payment == value,
                    selectedColor: AppColors.blueDark,
                    backgroundColor: AppColors.ice,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 12,
                    ),
                    onSelected: (_) => setSheet(() => payment = value),
                  ),
                ),
              );

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.96,
              maxChildSize: 0.98,
              builder: (_, scroll) => ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.phone_in_talk_rounded,
                        color: AppColors.blueDark,
                        size: 30,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Manual entry',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const Text(
                    'Customer called and ordered by phone.',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  field(name, 'Customer name', Icons.person_rounded),
                  field(
                    phone,
                    'Mobile number',
                    Icons.phone_rounded,
                    type: TextInputType.phone,
                  ),
                  field(address, 'Address', Icons.home_rounded, lines: 2),
                  field(
                    pincode,
                    'Pincode',
                    Icons.pin_drop_rounded,
                    type: TextInputType.number,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Products',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  for (final prod in products)
                    for (final v
                        in (prod['product_variants'] as List? ?? []).where(
                      (e) => e['is_active'] != false,
                    ))
                      Builder(
                        builder: (context) {
                          final key = '${prod['slug']}|${v['pack_label']}';
                          final q = qty[key] ?? 0;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  q > 0 ? AppColors.iceDeep : AppColors.paper,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: q > 0
                                    ? AppColors.blueDark
                                    : AppColors.hairlineStrong,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${prod['name']}',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${v['pack_label']} · ${money((v['price_paise'] as num).toInt())}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton.filledTonal(
                                  onPressed: q == 0
                                      ? null
                                      : () => setSheet(() => qty[key] = q - 1),
                                  icon: const Icon(Icons.remove_rounded),
                                ),
                                SizedBox(
                                  width: 36,
                                  child: Text(
                                    '$q',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                IconButton.filled(
                                  onPressed: () =>
                                      setSheet(() => qty[key] = q + 1),
                                  icon: const Icon(Icons.add_rounded),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  const SizedBox(height: 10),
                  const Text(
                    'Payment',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      payChoice(
                        'upi_paid',
                        'Paid by UPI',
                        Icons.account_balance_wallet_rounded,
                      ),
                      payChoice(
                        'cod',
                        'Cash on Delivery',
                        Icons.payments_rounded,
                      ),
                      payChoice(
                        'cash_collected',
                        'Cash collected',
                        Icons.check_circle_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  field(note, 'Note (optional)', Icons.note_alt_rounded),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.ice,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Total · Delivery FREE',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          money(totalPaise()),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: saving
                        ? null
                        : () async {
                            final items = <Map<String, dynamic>>[];
                            qty.forEach((key, q) {
                              if (q > 0) {
                                final parts = key.split('|');
                                items.add({
                                  'product_slug': parts[0],
                                  'pack_label': parts[1],
                                  'quantity': q,
                                });
                              }
                            });
                            if (items.isEmpty) {
                              _snack('Add at least one product.');
                              return;
                            }
                            setSheet(() => saving = true);
                            try {
                              final rows = await _db.rpc(
                                'ops_create_manual_order',
                                params: {
                                  'p_customer_name': name.text.trim(),
                                  'p_customer_phone': phone.text
                                              .replaceAll(RegExp(r'\D'), '')
                                              .length >
                                          10
                                      ? phone.text
                                          .replaceAll(RegExp(r'\D'), '')
                                          .substring(
                                            phone.text
                                                    .replaceAll(
                                                      RegExp(r'\D'),
                                                      '',
                                                    )
                                                    .length -
                                                10,
                                          )
                                      : phone.text.replaceAll(
                                          RegExp(r'\D'),
                                          '',
                                        ),
                                  'p_address_line': address.text.trim(),
                                  'p_landmark': null,
                                  'p_pincode': pincode.text.trim(),
                                  'p_note': note.text.trim(),
                                  'p_payment_choice': payment,
                                  'p_items': items,
                                },
                              );
                              if (!sheetContext.mounted) return;
                              Navigator.pop(sheetContext);
                              await _load();
                              final code = (rows as List).isNotEmpty
                                  ? (rows.first as Map)['order_code']
                                  : '';
                              _snack('Phone order saved: $code');
                            } catch (e) {
                              setSheet(() => saving = false);
                              _snack(friendly(e), error: true);
                            }
                          },
                    icon: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: AppColors.onDark,
                            ),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(
                      saving ? 'Saving…' : 'Save order',
                      style: const TextStyle(fontSize: 18),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(60),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filterBar() {
    const items = [
      ('all', 'All', Icons.list_rounded),
      ('new', 'New', Icons.fiber_new_rounded),
      ('confirmed', 'Confirmed', Icons.check_circle_rounded),
      ('packing', 'Packing', Icons.inventory_2_rounded),
      ('done', 'Delivered', Icons.home_rounded),
      ('cancelled', 'Cancelled', Icons.cancel_rounded),
      ('cash', 'Cash on Delivery', Icons.payments_rounded),
      ('upi', 'UPI Paid', Icons.qr_code_2_rounded),
    ];
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(
                  it.$3,
                  size: 19,
                  color: _filter == it.$1 ? Colors.white : AppColors.blueDark,
                ),
                label: Text(
                  '${it.$2} (${_orders.where((o) => _matchesFilter(o, it.$1)).length})',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _filter == it.$1 ? Colors.white : AppColors.ink,
                  ),
                ),
                backgroundColor: const Color(0xFFE8F5E9),
                selectedColor: AppColors.ink,
                selected: _filter == it.$1,
                onSelected: (_) => setState(() => _filter = it.$1),
              ),
            ),
        ],
      ),
    );
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final status = o['order_status'].toString();
    final next = _nextStep(o);
    final busy = _busyOrderId == o['id'].toString();
    final color = _statusColor(status);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 8,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            o['customer_name'].toString(),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (o['source'] == 'manual_phone') ...[
                          _chip(
                            Icons.phone_in_talk_rounded,
                            'Phone order',
                            AppColors.blueDark,
                          ),
                          const SizedBox(width: 6),
                        ],
                        _chip(_statusIcon(status), _statusLabel(status), color),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.phone_rounded,
                          size: 17,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${o['customer_phone']}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.receipt_long_rounded,
                          size: 17,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '${o['order_code']} · ${_when(o)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.shopping_basket_rounded,
                            size: 20,
                            color: AppColors.blueDark,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _itemsSummary(o),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _stepsRow(status),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          o['payment_method'] == 'cod'
                              ? Icons.payments_rounded
                              : Icons.qr_code_2_rounded,
                          size: 22,
                          color: AppColors.blueDark,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${_payLabel(o)}\n${_payStatusLabel(o['payment_status'].toString())}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'Total',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _money(o),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: AppColors.blueDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (next != null)
                      FilledButton.icon(
                        onPressed: busy ? null : () => next.$3(),
                        icon: busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.6,
                                  color: AppColors.onDark,
                                ),
                              )
                            : Icon(next.$2, size: 24),
                        label: Text(
                          busy ? 'Saving…' : next.$1,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2E7D32),
                          minimumSize: const Size.fromHeight(58),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _detail(o),
                            icon: const Icon(Icons.receipt_long_rounded),
                            label: const Text(
                              'Details',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => WhatsAppService.openWhatsAppChat(
                              '91${o['customer_phone']}',
                            ),
                            icon: const Icon(
                              Icons.chat_rounded,
                              color: AppColors.whatsapp,
                            ),
                            label: const Text(
                              'WhatsApp',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => WhatsAppService.callNumber(
                              '91${o['customer_phone']}',
                            ),
                            icon: const Icon(
                              Icons.call_rounded,
                              color: AppColors.blueDark,
                            ),
                            label: const Text(
                              'Call',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _adminPanel() {
    final now = DateTime.now();
    bool isToday(Map<String, dynamic> o) {
      final d = DateTime.tryParse(o['created_at'].toString())?.toLocal();
      return d != null &&
          d.day == now.day &&
          d.month == now.month &&
          d.year == now.year;
    }

    final todayOrders = _orders.where(isToday).toList();
    final pending = _orders.where((o) => o['order_status'] == 'placed').length;
    final packing = _orders
        .where((o) =>
            o['order_status'] == 'packing' ||
            o['order_status'] == 'out_for_delivery')
        .length;
    final delivered =
        _orders.where((o) => o['order_status'] == 'delivered').toList();
    final revenue =
        delivered.fold<num>(0, (a, o) => a + (o['total_paise'] as num)) / 100;
    final todayRevenue =
        todayOrders.fold<num>(0, (a, o) => a + (o['total_paise'] as num)) / 100;
    final upiToCheck = _orders
        .where((o) =>
            o['payment_method'] == 'upi' &&
            o['payment_status'] != 'verified' &&
            o['order_status'] != 'cancelled')
        .length;
    final cashToCollect = _orders
        .where((o) =>
            o['payment_method'] == 'cod' &&
            o['payment_status'] == 'cod_pending' &&
            o['order_status'] == 'delivered')
        .length;

    Widget statCard(String label, String value, IconData icon, Color color) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color, width: 1.6),
              boxShadow: AppShadows.card,
            ),
            child: Column(children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(height: 8),
              Text(value,
                  style: TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w900, color: color)),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800)),
            ]),
          ),
        );

    Widget actionRow(String title, String subtitle, int count, IconData icon,
            Color color, String filter) =>
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              radius: 26,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color, size: 27),
            ),
            title: Text(title,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            subtitle: Text(subtitle, style: const TextStyle(fontSize: 14)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: count > 0 ? color : AppColors.iceDeep,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('$count',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: count > 0
                            ? Colors.white
                            : AppColors.textSecondary)),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
            onTap: () => setState(() {
              _filter = filter;
              _tab = 0;
            }),
          ),
        );

    Widget guideCard(IconData icon, String title, String body) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: const Color(0xFFE8F5E9),
                  child: Icon(icon, color: AppColors.blueDark, size: 27),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(body,
                          style: const TextStyle(fontSize: 14.5, height: 1.45)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    return ListView(padding: const EdgeInsets.all(14), children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B5E20), Color(0xFF43A047)],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppShadows.raised,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Welcome, Admin',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Colors.white)),
            const SizedBox(height: 4),
            Text(
                'Today: ${todayOrders.length} orders · ₹${todayRevenue.toStringAsFixed(0)} sales',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFC8E6C9))),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _exportExcel,
              icon: const Icon(Icons.table_view_rounded),
              label: const Text('Download Excel report',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1B5E20),
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Row(children: [
        statCard('Orders today', '${todayOrders.length}',
            Icons.receipt_long_rounded, const Color(0xFFEF6C00)),
        const SizedBox(width: 10),
        statCard('Waiting confirm', '$pending', Icons.hourglass_top_rounded,
            const Color(0xFF1565C0)),
        const SizedBox(width: 10),
        statCard('Delivered sales', '₹${revenue.toStringAsFixed(0)}',
            Icons.payments_rounded, const Color(0xFF2E7D32)),
      ]),
      const SizedBox(height: 20),
      const Text('Work waiting for you',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
      const SizedBox(height: 4),
      const Text('Tap any row to open those orders.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
      const SizedBox(height: 12),
      actionRow('New orders to confirm', 'Check and confirm new orders',
          pending, Icons.fiber_new_rounded, const Color(0xFFEF6C00), 'new'),
      actionRow('UPI payments to check', 'Verify payment, then confirm',
          upiToCheck, Icons.qr_code_2_rounded, const Color(0xFF1565C0), 'upi'),
      actionRow('Orders packing', 'Pack and deliver these orders', packing,
          Icons.inventory_2_rounded, const Color(0xFF6A1B9A), 'packing'),
      actionRow(
          'Cash to collect',
          'Delivered Cash on Delivery orders',
          cashToCollect,
          Icons.payments_rounded,
          const Color(0xFF2E7D32),
          'cash'),
      const SizedBox(height: 12),
      const Text('Admin settings',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
      const SizedBox(height: 12),
      guideCard(
        Icons.settings_rounded,
        'Prices, UPI ID, support numbers',
        'Change in Supabase → Table Editor → app_settings / products. '
            'Support persons: support_1_name, support_1_number, '
            'support_2_name, support_2_number. '
            'Operations person cannot change these.',
      ),
      guideCard(
        Icons.people_rounded,
        'Admin & operations people',
        'Add login in Supabase Authentication → Users, then add a row in '
            'admin_users with role admin or staff. '
            'Staff sees only Operations. Admin sees Orders + Admin panel.',
      ),
      guideCard(
        Icons.inventory_2_rounded,
        'Products and prices',
        '19 products are live. Change price or pack in Supabase products / '
            'product_variants. Customers see the new price when they open the app.',
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (!_signedIn || _role == null) {
      return OpsSignInScreen(
        email: _email,
        password: _password,
        busy: _busy,
        showPassword: _showPassword,
        error: _error,
        onTogglePassword: () => setState(() => _showPassword = !_showPassword),
        onSubmit: _busy ? null : _signIn,
      );
    }
    final showOrders = !(_isAdmin && _tab == 1);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo_official.png',
              height: 38,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.storefront_rounded,
                color: AppColors.blueDark,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isAdmin ? 'Mahidhara Admin' : 'Mahidhara Operations',
                    style: const TextStyle(
                      fontFamily: 'BricolageGrotesque',
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    _isAdmin ? 'Admin panel' : 'Operations panel',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Download Excel',
            icon: const Icon(Icons.table_view_rounded),
            onPressed: _exportExcel,
          ),
          IconButton(
            tooltip: 'Refresh orders',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await _db.auth.signOut();
              setState(() {
                _orders = [];
                _role = null;
              });
            },
          ),
        ],
      ),
      body: !showOrders
          ? _adminPanel()
          : RefreshIndicator(
              onRefresh: _load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (_error != null)
                    SliverToBoxAdapter(
                      child: Container(
                        width: double.infinity,
                        color: AppColors.errorSurface,
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: AppColors.error),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                          child: TextField(
                            controller: _search,
                            onChanged: (v) => setState(() => _query = v),
                            decoration: InputDecoration(
                              hintText:
                                  'Search customer name, phone or order number',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () => setState(() {
                                        _search.clear();
                                        _query = '';
                                      }),
                                    ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        _filterBar(),
                      ],
                    ),
                  ),
                  if (_visible.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Column(
                          children: [
                            Icon(
                              Icons.receipt_long_rounded,
                              size: 72,
                              color: AppColors.sky,
                            ),
                            SizedBox(height: 16),
                            Text(
                              'No orders here.\nPull down to refresh, or tap All above.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.all(12),
                      sliver: SliverList.builder(
                        itemCount: _visible.length,
                        itemBuilder: (_, i) => _orderCard(_visible[i]),
                      ),
                    ),
                ],
              ),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _isAdmin && _tab == 1 ? 2 : 0,
        onDestinationSelected: (i) {
          if (i == 1) {
            _manualEntry();
          } else if (i == 2) {
            setState(() => _tab = 1);
          } else {
            setState(() => _tab = 0);
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_rounded),
            label: 'Orders',
          ),
          const NavigationDestination(
            icon: Icon(Icons.phone_in_talk_rounded),
            label: 'Manual entry',
          ),
          if (_isAdmin)
            const NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_rounded),
              label: 'Admin',
            ),
        ],
      ),
    );
  }
}

/// Full-forest sign-in screen for the Ops app. Kept as its own widget so it
/// can be rendered in golden tests without a Supabase session.
class OpsSignInScreen extends StatelessWidget {
  final TextEditingController email;
  final TextEditingController password;
  final bool busy;
  final bool showPassword;
  final String? error;
  final VoidCallback onTogglePassword;
  final VoidCallback? onSubmit;
  const OpsSignInScreen({
    super.key,
    required this.email,
    required this.password,
    required this.busy,
    required this.showPassword,
    required this.error,
    required this.onTogglePassword,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.deep),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 92,
                      height: 92,
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: AppColors.paper,
                        shape: BoxShape.circle,
                        boxShadow: AppShadows.hero,
                      ),
                      child: Image.asset(
                        'assets/images/logo_official.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.storefront_rounded,
                          size: 48,
                          color: AppColors.blueDark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Mahidhara Ops',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'BricolageGrotesque',
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: AppColors.onDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Orders, packing and delivery for the farm team',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onDarkMuted,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(AppRadius.sheet),
                      boxShadow: AppShadows.hero,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Sign in',
                          style: TextStyle(
                            fontFamily: 'BricolageGrotesque',
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            hintText: 'Enter your email',
                            prefixIcon: Icon(Icons.email_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: password,
                          obscureText: !showPassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            hintText: 'Enter your password',
                            prefixIcon: const Icon(Icons.lock_rounded),
                            suffixIcon: IconButton(
                              tooltip: showPassword
                                  ? 'Hide password'
                                  : 'Show password',
                              icon: Icon(
                                showPassword
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                              ),
                              onPressed: onTogglePassword,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              error!,
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                color: AppColors.error,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        FilledButton(
                          onPressed: onSubmit,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(54),
                          ),
                          child: Text(
                            busy ? 'Signing in…' : 'Sign in',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Staff only · access is checked against admin users',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onDarkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
