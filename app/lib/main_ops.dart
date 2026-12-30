/// Mahidhara Ops — separate app (flavor `ops`, com.mahidharafarms.ops).
/// Build: flutter build apk --release --flavor ops -t lib/main_ops.dart
/// Login: email + password. Admin sees Admin panel, operations (staff)
/// sees Operations panel. Role comes from public.admin_users.
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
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
    return 'This order was just updated. Pull to refresh and try again.';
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
  List<Map<String, dynamic>> _orders = [];
  String? _role;
  String? _error;
  bool _busy = false;
  int _tab = 0;

  SupabaseClient get _db => Supabase.instance.client;
  bool get _signedIn => _db.auth.currentSession != null;
  bool get _isAdmin => _role == 'admin';

  @override
  void initState() {
    super.initState();
    if (_signedIn) _afterLogin();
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
    setState(() { _busy = true; _error = null; });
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
      final rows = await _db.from('orders').select()
          .order('created_at', ascending: false).limit(100);
      if (mounted) {
        setState(() => _orders = List<Map<String, dynamic>>.from(rows));
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendly(e));
    }
  }

  Future<void> _act(Future<void> Function() fn) async {
    setState(() { _busy = true; _error = null; });
    try {
      await fn();
      await _load();
    } catch (e) {
      setState(() => _error = friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(Map<String, dynamic> o, String next) =>
      _act(() => _db.rpc('ops_set_order_status', params: {
            'p_order_id': o['id'],
            'p_expected': o['order_status'],
            'p_new': next,
          }));

  List<Widget> _actions(Map<String, dynamic> o) {
    final status = o['order_status'] as String;
    final method = o['payment_method'] as String;
    final pay = o['payment_status'] as String;
    Widget btn(String label, VoidCallback fn, {bool danger = false}) =>
        Padding(
          padding: const EdgeInsets.only(right: 8, top: 8),
          child: danger
              ? OutlinedButton(
                  onPressed: _busy ? null : fn,
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error),
                  child: Text(label))
              : FilledButton(
                  onPressed: _busy ? null : fn, child: Text(label)),
        );
    final out = <Widget>[];
    if (status == 'placed' && method == 'upi' && pay != 'verified') {
      out.add(btn('1. Verify payment', () => _act(() => _db.rpc(
          'ops_verify_payment',
          params: {'p_order_id': o['id'], 'p_verified': true}))));
      out.add(btn('Reject payment', () => _act(() => _db.rpc(
          'ops_verify_payment', params: {
            'p_order_id': o['id'],
            'p_verified': false,
            'p_reason': 'Payment not matched'
          })), danger: true));
    } else if (status == 'placed') {
      out.add(btn('Confirm order', () => _setStatus(o, 'confirmed')));
    } else if (status == 'confirmed') {
      out.add(btn('Start packing', () => _setStatus(o, 'packing')));
    } else if (status == 'packing') {
      out.add(btn('Out for delivery',
          () => _setStatus(o, 'out_for_delivery')));
    } else if (status == 'out_for_delivery') {
      out.add(btn('Delivered', () => _setStatus(o, 'delivered')));
    } else if (status == 'delivered' &&
        method == 'cod' &&
        pay != 'collected') {
      out.add(btn('Cash collected', () => _act(() => _db
          .rpc('ops_collect_cod', params: {'p_order_id': o['id']}))));
    }
    if (!['delivered', 'cancelled'].contains(status)) {
      out.add(btn('Cancel order', () => _confirmCancel(o), danger: true));
    }
    return out;
  }

  Future<void> _confirmCancel(Map<String, dynamic> o) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: Text('${o['order_code']} will be cancelled.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes, cancel')),
        ],
      ),
    );
    if (yes == true) await _setStatus(o, 'cancelled');
  }

  Future<void> _detail(Map<String, dynamic> o) async {
    final items =
        await _db.from('order_items').select().eq('order_id', o['id']);
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(o['order_code'].toString(),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('${o['customer_name']} · ${o['customer_phone']}'),
              Text('${o['address_line']}'),
              Text('${o['landmark'] ?? ''} ${o['pincode']}'),
              if ((o['delivery_note'] ?? '').toString().isNotEmpty)
                Text('Note: ${o['delivery_note']}'),
              const Divider(height: 24),
              ...(items as List).map((i) => Text(
                  '• ${i['product_name_snapshot']} ${i['pack_label_snapshot']} × ${i['quantity']}')),
              const Divider(height: 24),
              Text(
                  'Total ₹${(o['total_paise'] as num) / 100} · '
                  '${o['payment_method'] == 'cod' ? 'Cash on Delivery' : 'UPI'} · '
                  'Payment: ${o['payment_status']}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Wrap(children: _actions(o)),
            ],
          ),
        ),
      ),
    );
  }

  String _stepHint(Map<String, dynamic> o) {
    final s = o['order_status'], m = o['payment_method'], p = o['payment_status'];
    if (s == 'placed' && m == 'upi' && p != 'verified') {
      return 'Next: check screenshot on WhatsApp, then Verify payment';
    }
    return switch (s) {
      'placed' => 'Next: Confirm order',
      'confirmed' => 'Next: Start packing',
      'packing' => 'Next: Out for delivery',
      'out_for_delivery' => 'Next: Delivered',
      'delivered' => m == 'cod' && p != 'collected'
          ? 'Next: Cash collected'
          : 'Completed',
      'cancelled' => 'Cancelled',
      _ => '',
    };
  }

  Widget _ordersList() => RefreshIndicator(
        onRefresh: _load,
        child: _orders.isEmpty
            ? ListView(children: const [
                Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No orders yet. Pull down to refresh.',
                      textAlign: TextAlign.center),
                )
              ])
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _orders.length,
                itemBuilder: (_, i) {
                  final o = _orders[i];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.iceDeep,
                        child: Icon(
                          o['payment_method'] == 'cod'
                              ? Icons.payments_outlined
                              : Icons.qr_code_2,
                          color: AppColors.blueDark,
                        ),
                      ),
                      onTap: () => _detail(o),
                      title: Text(
                          '${o['order_code']} · ₹${(o['total_paise'] as num) / 100}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold)),
                      subtitle: Text(
                          '${o['customer_name']} · ${o['customer_phone']}\n'
                          '${o['payment_method'] == 'cod' ? 'COD' : 'UPI'} · '
                          '${o['order_status']} · payment ${o['payment_status']}\n'
                          '${_stepHint(o)}'),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  );
                },
              ),
      );

  Widget _adminPanel() {
    final now = DateTime.now();
    final today = _orders.where((o) {
      final d = DateTime.tryParse(o['created_at'].toString());
      return d != null && d.day == now.day && d.month == now.month && d.year == now.year;
    }).length;
    final pending =
        _orders.where((o) => o['order_status'] == 'placed').length;
    final revenue = _orders
        .where((o) => o['order_status'] == 'delivered')
        .fold<num>(0, (a, o) => a + (o['total_paise'] as num)) / 100;
    Widget stat(String label, String value) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text(value,
                    style: Theme.of(context).textTheme.headlineSmall),
                Text(label, textAlign: TextAlign.center),
              ]),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.all(12), children: [
      Row(children: [
        stat('Orders today', '$today'),
        stat('Waiting confirm', '$pending'),
        stat('Delivered', '₹$revenue'),
      ]),
      const SizedBox(height: 12),
      const Card(
        child: ListTile(
          leading: Icon(Icons.settings),
          title: Text('Prices, UPI ID, numbers'),
          subtitle: Text(
              'Change in Supabase → Table Editor → app_settings / products. '
              'Operations person cannot change these.'),
        ),
      ),
      const Card(
        child: ListTile(
          leading: Icon(Icons.people),
          title: Text('Admin & operations people'),
          subtitle: Text(
              'Add login in Authentication → Users, then add row in '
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
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(children: [
                    Image.asset('assets/images/logo_mark_light.png',
                        height: 72,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.storefront,
                            size: 64, color: AppColors.skyOnDark)),
                    const SizedBox(height: 12),
                    Text('Mahidhara Ops',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(color: AppColors.onDark)),
                    const Text('Admin & operations sign in',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.onDarkMuted)),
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
                  child: Text(_busy ? 'Signing in…' : 'Sign in'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdmin ? 'Mahidhara Admin' : 'Mahidhara Operations'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await _db.auth.signOut();
              setState(() { _orders = []; _role = null; });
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
            child: Text(_error!,
                style: const TextStyle(color: AppColors.error)),
          ),
        Expanded(
            child: _isAdmin && _tab == 1 ? _adminPanel() : _ordersList()),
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
