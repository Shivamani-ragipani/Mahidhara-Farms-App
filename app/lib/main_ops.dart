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
      url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseAnonKey);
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
  String? _busyOrderId; // order action in progress (blocks double-tap)
  int _tab = 0;
  String _filter = 'all';
  String _query = '';

  SupabaseClient get _db => Supabase.instance.client;
  bool get _signedIn => _db.auth.currentSession != null;
  bool get _isAdmin => _role == 'admin';

  @override
  void initState() {
    super.initState();
    if (_signedIn) _afterLogin();
  }

  @override
  void dispose() {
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
        setState(() => _error =
            'This account is not added as admin or operations. Ask admin to add you.');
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
          email: _email.text.trim(), password: _password.text);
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
              '*, order_items(product_name_snapshot, pack_label_snapshot, quantity, line_total_paise)')
          .order('created_at', ascending: false)
          .limit(100);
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
            .limit(100);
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
      ..showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.error : AppColors.blueDark,
        duration: const Duration(seconds: 3),
      ));
  }

  /// Runs one order action. On success: refresh list, show success,
  /// return true (caller closes the detail sheet). Double-taps are
  /// blocked while saving, so the same step can never fire twice.
  Future<bool> _perform(
      Map<String, dynamic> o, Future<void> Function() fn, String done) async {
    if (_busyOrderId != null) return false;
    setState(() => _busyOrderId = o['id'].toString());
    try {
      await fn();
      await _load();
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
          () => _db.rpc('ops_set_order_status', params: {
                'p_order_id': o['id'],
                'p_expected': o['order_status'],
                'p_new': next,
              }),
          done);

  /// The one next step for this order: (label, icon, action).
  (String, IconData, Future<bool> Function())? _nextStep(
      Map<String, dynamic> o) {
    final status = o['order_status'] as String;
    final method = o['payment_method'] as String;
    final pay = o['payment_status'] as String;
    if (status == 'placed' && method == 'upi' && pay != 'verified') {
      return (
        'Verify payment',
        Icons.verified_rounded,
        () => _perform(
            o,
            () => _db.rpc('ops_verify_payment',
                params: {'p_order_id': o['id'], 'p_verified': true}),
            'Payment verified')
      );
    }
    return switch (status) {
      'placed' => (
          'Confirm order',
          Icons.check_circle_rounded,
          () => _setStatus(o, 'confirmed', 'Order confirmed')
        ),
      'confirmed' => (
          'Start packing',
          Icons.inventory_2_rounded,
          () => _setStatus(o, 'packing', 'Packing started')
        ),
      'packing' => (
          'Delivered',
          Icons.home_rounded,
          () => _setStatus(o, 'delivered', 'Order delivered')
        ),
      // Legacy orders only: 'Out for delivery' step is removed.
      'out_for_delivery' => (
          'Delivered',
          Icons.home_rounded,
          () => _setStatus(o, 'delivered', 'Order delivered')
        ),
      'delivered' when method == 'cod' && pay != 'collected' => (
          'Cash collected',
          Icons.payments_rounded,
          () => _perform(
              o,
              () => _db.rpc('ops_collect_cod', params: {'p_order_id': o['id']}),
              'Cash collected')
        ),
      _ => null,
    };
  }

  Future<bool> _rejectPayment(Map<String, dynamic> o) => _perform(
      o,
      () => _db.rpc('ops_verify_payment', params: {
            'p_order_id': o['id'],
            'p_verified': false,
            'p_reason': 'Payment not matched'
          }),
      'Payment rejected');

  Future<bool> _confirmCancel(Map<String, dynamic> o) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: Text(
            '${o['customer_name']} · ${o['order_code']}\nThis order will be cancelled.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: AppColors.onDark),
              child: const Text('Yes, cancel order')),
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
        .map((i) =>
            '${i['product_name_snapshot']} ${i['pack_label_snapshot']} × ${i['quantity']}')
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
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.blueDark)),
                  const SizedBox(height: 6),
                  ...children,
                ],
              ),
            );

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                20, 4, 20, 20 + MediaQuery.viewInsetsOf(sheetContext).bottom),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(order['customer_name'].toString(),
                            style: Theme.of(context).textTheme.headlineSmall),
                      ),
                      _chip(_statusIcon(status), _statusLabel(status)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${order['order_code']} · ${_when(order)}',
                      style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 16),
                  _stepsRow(status),
                  const SizedBox(height: 20),
                  section('Who ordered', [
                    Text('Phone: ${order['customer_phone']}',
                        style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => WhatsAppService.openWhatsAppChat(
                              '91${order['customer_phone']}'),
                          icon: const Icon(Icons.chat_rounded),
                          label: const Text('WhatsApp'),
                          style: FilledButton.styleFrom(
                              backgroundColor: AppColors.whatsapp,
                              foregroundColor: AppColors.onDark,
                              minimumSize: const Size.fromHeight(52)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => WhatsAppService.callNumber(
                              '91${order['customer_phone']}'),
                          icon: const Icon(Icons.call_rounded),
                          label: const Text('Call customer'),
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52)),
                        ),
                      ),
                    ]),
                  ]),
                  section('Items to pack', [
                    if (_items(order).isEmpty)
                      const Text('No items found for this order.')
                    else
                      for (final i in _items(order))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const Icon(Icons.check_box_outline_blank_rounded,
                                  size: 20, color: AppColors.blueDark),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                    '${i['product_name_snapshot']} (${i['pack_label_snapshot']}) × ${i['quantity']}',
                                    style: const TextStyle(fontSize: 16)),
                              ),
                            ],
                          ),
                        ),
                  ]),
                  section('Delivery address', [
                    Text('${order['address_line']}',
                        style: const TextStyle(fontSize: 16)),
                    if ((order['landmark'] ?? '').toString().isNotEmpty)
                      Text('Landmark: ${order['landmark']}'),
                    Text('Pincode: ${order['pincode']}'),
                    if ((order['delivery_note'] ?? '').toString().isNotEmpty)
                      Text('Note: ${order['delivery_note']}'),
                  ]),
                  section('Payment', [
                    Text('${_payLabel(order)} · '
                        '${_payStatusLabel(order['payment_status'].toString())}'),
                    Text('Total: ${_money(order)} · Delivery: FREE',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                    if (status == 'placed' &&
                        order['payment_method'] == 'upi' &&
                        order['payment_status'] != 'verified')
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                            'Check the payment screenshot on WhatsApp, then tap Verify payment.'),
                      ),
                  ]),
                  if (next != null)
                    FilledButton.icon(
                      onPressed: busy ? null : () => run(next.$3),
                      icon: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.4, color: AppColors.onDark))
                          : Icon(next.$2),
                      label: Text(busy ? 'Saving…' : next.$1,
                          style: const TextStyle(fontSize: 17)),
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(58)),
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
                          minimumSize: const Size.fromHeight(52)),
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
                          minimumSize: const Size.fromHeight(52)),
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

  Widget _chip(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.iceDeep,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: AppColors.blueDark),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppColors.blueDark)),
        ]),
      );

  Widget _stepsRow(String status) {
    const steps = [
      ('placed', 'New'),
      ('confirmed', 'Confirmed'),
      ('packing', 'Packing'),
      ('delivered', 'Delivered'),
    ];
    if (status == 'cancelled') {
      return const Row(children: [
        Icon(Icons.cancel_rounded, color: AppColors.error),
        SizedBox(width: 8),
        Text('This order is cancelled.',
            style:
                TextStyle(color: AppColors.error, fontWeight: FontWeight.w800)),
      ]);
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
              Text(steps[i].$2,
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight:
                          i == current ? FontWeight.w800 : FontWeight.w600,
                      color: i == current
                          ? AppColors.blueDark
                          : AppColors.textTertiary)),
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
      'Total (Rs)'
    ];
    for (var i = 0; i < cols.length; i++) {
      final c = sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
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
        final c = sheet
            .cell(xl.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: r));
        c.value = vals[i] is num
            ? xl.DoubleCellValue((vals[i] as num).toDouble())
            : xl.TextCellValue(vals[i].toString());
        if (r.isEven) {
          c.cellStyle = xl.CellStyle(
              backgroundColorHex: xl.ExcelColor.fromHexString('#E8F5E9'));
        }
      }
      r++;
    }
    final bytes = book.encode();
    if (bytes == null) return;
    await Share.shareXFiles([
      XFile.fromData(Uint8List.fromList(bytes),
          name: 'Mahidhara-Orders.xlsx',
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
    ], text: 'Mahidhara Farms orders');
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
                avatar: Icon(it.$3, size: 18),
                label: Text(
                    '${it.$2} (${_orders.where((o) => _matchesFilter(o, it.$1)).length})'),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(o['customer_name'].toString(),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                _chip(_statusIcon(status), _statusLabel(status)),
              ],
            ),
            const SizedBox(height: 4),
            Text('${o['customer_phone']} · ${o['order_code']} · ${_when(o)}',
                style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Text(_itemsSummary(o), style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                    o['payment_method'] == 'cod'
                        ? Icons.payments_rounded
                        : Icons.qr_code_2_rounded,
                    size: 19,
                    color: AppColors.blueDark),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                      '${_payLabel(o)} · ${_payStatusLabel(o['payment_status'].toString())}'),
                ),
                Text(_money(o),
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 12),
            if (next != null)
              FilledButton.icon(
                onPressed: busy ? null : () => next.$3(),
                icon: busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: AppColors.onDark))
                    : Icon(next.$2),
                label: Text(busy ? 'Saving…' : next.$1,
                    style: const TextStyle(fontSize: 16)),
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54)),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _detail(o),
                    icon: const Icon(Icons.receipt_long_rounded),
                    label: const Text('Details'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'WhatsApp customer',
                  onPressed: () => WhatsAppService.openWhatsAppChat(
                      '91${o['customer_phone']}'),
                  icon:
                      const Icon(Icons.chat_rounded, color: AppColors.whatsapp),
                ),
                IconButton.filledTonal(
                  tooltip: 'Call customer',
                  onPressed: () =>
                      WhatsAppService.callNumber('91${o['customer_phone']}'),
                  icon:
                      const Icon(Icons.call_rounded, color: AppColors.blueDark),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _ordersList() => RefreshIndicator(
        onRefresh: _load,
        child: _visible.isEmpty
            ? ListView(children: const [
                Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                      'No orders here.\nPull down to refresh, or tap All above.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16)),
                )
              ])
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _visible.length,
                itemBuilder: (_, i) => _orderCard(_visible[i]),
              ),
      );

  Widget _adminPanel() {
    final now = DateTime.now();
    final today = _orders.where((o) {
      final d = DateTime.tryParse(o['created_at'].toString())?.toLocal();
      return d != null &&
          d.day == now.day &&
          d.month == now.month &&
          d.year == now.year;
    }).length;
    final pending = _orders.where((o) => o['order_status'] == 'placed').length;
    final revenue = _orders
            .where((o) => o['order_status'] == 'delivered')
            .fold<num>(0, (a, o) => a + (o['total_paise'] as num)) /
        100;
    Widget stat(String label, String value) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text(value, style: Theme.of(context).textTheme.headlineSmall),
                Text(label, textAlign: TextAlign.center),
              ]),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.all(12), children: [
      Row(children: [
        stat('Orders today', '$today'),
        stat('Waiting confirm', '$pending'),
        stat('Delivered', '₹${revenue.toStringAsFixed(0)}'),
      ]),
      const SizedBox(height: 12),
      const Card(
        child: ListTile(
          leading: Icon(Icons.settings),
          title: Text('Prices, UPI ID, support numbers'),
          subtitle: Text(
              'Change in Supabase → Table Editor → app_settings / products. '
              'Support persons: support_1_name, support_1_number, '
              'support_2_name, support_2_number. '
              'Operations person cannot change these.'),
        ),
      ),
      const Card(
        child: ListTile(
          leading: Icon(Icons.people),
          title: Text('Admin & operations people'),
          subtitle: Text('Add login in Authentication → Users, then add row in '
              'admin_users with role admin or staff.'),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (!_signedIn || _role == null) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(children: [
                    Image.asset('assets/images/logo_official.png',
                        height: 96,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.storefront,
                            size: 64,
                            color: AppColors.blueDark)),
                    const SizedBox(height: 12),
                    Text('Mahidhara Ops',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(color: AppColors.textPrimary)),
                    const Text('Admin & operations sign in',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary)),
                  ]),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Password', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_error!,
                        style: const TextStyle(color: AppColors.error)),
                  ),
                FilledButton(
                  onPressed: _busy ? null : _signIn,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54)),
                  child: Text(_busy ? 'Signing in…' : 'Sign in'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final showOrders = !(_isAdmin && _tab == 1);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdmin ? 'Mahidhara Admin' : 'Mahidhara Operations'),
        actions: [
          IconButton(
              tooltip: 'Download Excel',
              icon: const Icon(Icons.table_view_rounded),
              onPressed: _exportExcel),
          IconButton(
              tooltip: 'Refresh orders',
              icon: const Icon(Icons.refresh),
              onPressed: _load),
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
      body: Column(children: [
        if (_error != null)
          Container(
            width: double.infinity,
            color: AppColors.errorSurface,
            padding: const EdgeInsets.all(12),
            child:
                Text(_error!, style: const TextStyle(color: AppColors.error)),
          ),
        if (showOrders) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search customer name, phone or order number',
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
                    borderRadius: BorderRadius.circular(999)),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          _filterBar(),
        ],
        Expanded(child: showOrders ? _ordersList() : _adminPanel()),
      ]),
      bottomNavigationBar: _isAdmin
          ? NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.receipt_long), label: 'Orders'),
                NavigationDestination(
                    icon: Icon(Icons.admin_panel_settings),
                    label: 'Admin panel'),
              ],
            )
          : null,
    );
  }
}
