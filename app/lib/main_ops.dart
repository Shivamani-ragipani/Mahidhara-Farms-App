/// Mahidhara Farms Operations app entry point (separate from customer app).
/// Build: flutter build apk --release -t lib/main_ops.dart
/// Staff/admin sign in with Supabase Auth; all actions go through
/// ops_* RPCs (migration 003). Publishable key only — never service_role.
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';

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
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
        home: const OpsHome(),
      );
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
  String? _error;
  bool _busy = false;

  SupabaseClient get _db => Supabase.instance.client;
  @override
  void initState() { super.initState(); if (_signedIn) _load(); }
  Future<void> _detail(Map<String, dynamic> o) async {
    final items = await _db.from('order_items').select().eq('order_id', o['id']);
    if (!mounted) return;
    showDialog<void>(context: context, builder: (_) => AlertDialog(
      title: Text(o['order_code'].toString()),
      content: SingleChildScrollView(child: Text(
        '${o['customer_name']} · ${o['customer_phone']}\n'
        '${o['address_line']}\n${o['landmark'] ?? ''} ${o['pincode']}\n'
        'Note: ${o['delivery_note'] ?? '-'}\n\n'
        '${(items as List).map((i) => '${i['product_name_snapshot']} ${i['pack_label_snapshot']} x${i['quantity']}').join('\n')}\n\n'
        'Total ₹${(o['total_paise'] as num) / 100} · ${o['payment_method']} · ${o['payment_status']}')),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    ));
  }
  bool get _signedIn => _db.auth.currentSession != null;

  Future<void> _signIn() async {
    setState(() { _busy = true; _error = null; });
    try {
      await _db.auth.signInWithPassword(
          email: _email.text.trim(), password: _password.text);
      await _load();
    } catch (e) {
      setState(() => _error = 'Sign-in failed. Check email/password.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() async {
    final rows = await _db.from('orders').select()
        .order('created_at', ascending: false).limit(50);
    setState(() => _orders = List<Map<String, dynamic>>.from(rows));
  }

  Future<void> _act(Future<void> Function() fn) async {
    setState(() { _busy = true; _error = null; });
    try { await fn(); await _load(); }
    catch (e) { setState(() => _error = e.toString()); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    if (!_signedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mahidhara Ops — Sign in')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
            TextField(controller: _password, obscureText: true,
                decoration: const InputDecoration(labelText: 'Password')),
            const SizedBox(height: 16),
            if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
            FilledButton(onPressed: _busy ? null : _signIn, child: const Text('Sign in')),
          ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Orders'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        IconButton(icon: const Icon(Icons.logout), onPressed: () async {
          await _db.auth.signOut(); setState(() => _orders = []);
        }),
      ]),
      body: Column(children: [
        if (_error != null) Padding(padding: const EdgeInsets.all(12),
            child: Text(_error!, style: const TextStyle(color: Colors.red))),
        Expanded(child: ListView.builder(
          itemCount: _orders.length,
          itemBuilder: (_, i) {
            final o = _orders[i];
            return Card(child: ListTile(
              onTap: () => _detail(o),
              title: Text('${o['order_code']} · ₹${(o['total_paise'] as num) / 100}'),
              subtitle: Text('${o['customer_name']} · ${o['customer_phone']}\n'
                  '${o['order_status']} · ${o['payment_method']} · ${o['payment_status']}'),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (v) => _act(() async {
                  if (v == 'verify') {
                    await _db.rpc('ops_verify_payment',
                        params: {'p_order_id': o['id'], 'p_verified': true});
                  } else if (v == 'reject') {
                    await _db.rpc('ops_verify_payment', params: {
                      'p_order_id': o['id'], 'p_verified': false,
                      'p_reason': 'Payment not matched'});
                  } else {
                    await _db.rpc('ops_set_order_status', params: {
                      'p_order_id': o['id'],
                      'p_expected': o['order_status'], 'p_new': v});
                  }
                }),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'verify', child: Text('Verify payment')),
                  PopupMenuItem(value: 'reject', child: Text('Reject payment')),
                  PopupMenuItem(value: 'confirmed', child: Text('Confirm')),
                  PopupMenuItem(value: 'packing', child: Text('Packing')),
                  PopupMenuItem(value: 'out_for_delivery', child: Text('Out for delivery')),
                  PopupMenuItem(value: 'delivered', child: Text('Delivered')),
                  PopupMenuItem(value: 'cancelled', child: Text('Cancel')),
                ],
              ),
            ));
          },
        )),
      ]),
    );
  }
}
