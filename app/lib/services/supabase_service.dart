import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../data/catalog.dart';
import '../models/models.dart';
import 'services.dart';

/// Supabase integration (FREE TIER, separate Mahidhara Farms project).
///
/// Fallback contract: if AppConfig.supabaseUrl/supabaseAnonKey are empty
/// placeholders, or any network call fails/times out, the app keeps
/// working exactly as the local v1 (bundled catalogue, on-phone
/// history, WhatsApp orders). Nothing here may crash ordering.
///
/// Security: only the publishable/anon key is used. Row Level Security
/// + security-definer RPCs protect the data; the server recomputes all
/// prices/totals in place_order(). Never add a service_role key here.

String friendlyOrderError(String code) => switch (code) {
      'RATE_LIMITED' =>
        'Too many orders from this number. Please wait a while or contact us on WhatsApp.',
      'ITEM_UNAVAILABLE' =>
        'One item in your cart is no longer available. Please review your cart.',
      'MINIMUM_NOT_REACHED' => 'Minimum order amount not reached.',
      'UTR_ALREADY_USED' => 'This UTR was already used for another order.',
      'INVALID_PHONE' => 'Please enter a valid 10-digit mobile number.',
      'INVALID_PINCODE' => 'Please enter a valid 6-digit pincode.',
      _ => code.contains('_')
          ? 'We could not place this order. Please review and try again.'
          : code,
    };

sealed class PlaceOrderResult {
  const PlaceOrderResult();
}

class PlaceOrderSuccess extends PlaceOrderResult {
  const PlaceOrderSuccess(this.row);
  final Map<String, dynamic> row;
}

class PlaceOrderRejected extends PlaceOrderResult {
  const PlaceOrderRejected(this.message);
  final String message;
}

class PlaceOrderUnavailable extends PlaceOrderResult {
  const PlaceOrderUnavailable();
}

/// True when the amount the customer was asked to pay by UPI equals
/// the server-computed total (paise). Mismatch = flag for manual
/// verification, never auto-verify.
bool upiAmountReconciles(
        {required int localTotalRupees, required int serverTotalPaise}) =>
    localTotalRupees * 100 == serverTotalPaise;

class RemoteSettings {
  final int deliveryFeeRupees;
  final int freeDeliveryAboveRupees;
  final int minimumOrderRupees;
  final String? whatsappNumber;
  final String? operationsWhatsappNumber;
  final String? upiId;
  final String? support1Name;
  final String? support1Number;
  final String? support2Name;
  final String? support2Number;
  final String? supportTimings;

  const RemoteSettings({
    this.deliveryFeeRupees = AppConfig.deliveryFee,
    this.freeDeliveryAboveRupees = AppConfig.freeDeliveryAbove,
    this.minimumOrderRupees = AppConfig.minimumOrder,
    this.whatsappNumber,
    this.operationsWhatsappNumber,
    this.upiId,
    this.support1Name,
    this.support1Number,
    this.support2Name,
    this.support2Number,
    this.supportTimings,
  });

  Map<String, dynamic> toJson() => {
        'deliveryFeeRupees': deliveryFeeRupees,
        'freeDeliveryAboveRupees': freeDeliveryAboveRupees,
        'minimumOrderRupees': minimumOrderRupees,
        'whatsappNumber': whatsappNumber,
        'operationsWhatsappNumber': operationsWhatsappNumber,
        'upiId': upiId,
        'support1Name': support1Name,
        'support1Number': support1Number,
        'support2Name': support2Name,
        'support2Number': support2Number,
        'supportTimings': supportTimings,
      };

  factory RemoteSettings.fromJson(Map<String, dynamic> j) => RemoteSettings(
        deliveryFeeRupees:
            (j['deliveryFeeRupees'] as num?)?.toInt() ?? AppConfig.deliveryFee,
        freeDeliveryAboveRupees:
            (j['freeDeliveryAboveRupees'] as num?)?.toInt() ??
                AppConfig.freeDeliveryAbove,
        minimumOrderRupees: (j['minimumOrderRupees'] as num?)?.toInt() ??
            AppConfig.minimumOrder,
        whatsappNumber: j['whatsappNumber'] as String?,
        operationsWhatsappNumber: j['operationsWhatsappNumber'] as String?,
        upiId: j['upiId'] as String?,
        support1Name: j['support1Name'] as String?,
        support1Number: j['support1Number'] as String?,
        support2Name: j['support2Name'] as String?,
        support2Number: j['support2Number'] as String?,
        supportTimings: j['supportTimings'] as String?,
      );

  /// Parses app_settings rows: [{key: ..., value: ...}, ...]
  factory RemoteSettings.fromRows(List<dynamic> rows) {
    final map = <String, dynamic>{
      for (final r in rows) (r as Map)['key'].toString(): (r)['value'],
    };
    int paise(String key, int fallbackRupees) {
      final v = map[key];
      if (v is num) return paiseToRupees(v.toInt());
      return fallbackRupees;
    }

    String? str(String key) {
      final v = map[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    return RemoteSettings(
      deliveryFeeRupees: paise('delivery_fee_paise', AppConfig.deliveryFee),
      freeDeliveryAboveRupees:
          paise('free_delivery_threshold_paise', AppConfig.freeDeliveryAbove),
      minimumOrderRupees: paise('min_order_paise', AppConfig.minimumOrder),
      whatsappNumber: str('whatsapp_number'),
      operationsWhatsappNumber: str('operations_whatsapp_number'),
      upiId: str('upi_id'),
      support1Name: str('support_1_name'),
      support1Number: str('support_1_number'),
      support2Name: str('support_2_name'),
      support2Number: str('support_2_number'),
      supportTimings: str('support_timings'),
    );
  }
}

/// Friendly label for a server payment_status.
String paymentStatusLabel(String? code) => switch (code) {
      'pending_verification' => OrderStatus.paymentVerificationPending,
      'verified' => 'Payment Verified',
      'rejected' => 'Payment Rejected — please contact us',
      'cod_pending' => OrderStatus.codConfirmationPending,
      'collected' => 'Cash Collected',
      _ => code ?? '',
    };

String orderStatusLabel(String? code) => switch (code) {
      'placed' => 'Placed',
      'confirmed' => 'Confirmed',
      'packing' => 'Packing',
      'out_for_delivery' => 'Packing',
      'delivered' => 'Delivered',
      'cancelled' => 'Cancelled',
      _ => code ?? '',
    };

/// App feedback category label -> database code.
String feedbackCategoryCode(String label) => switch (label) {
      'Product quality' => 'product_quality',
      'Delivery' => 'delivery',
      'Payment' => 'payment',
      'App problem' => 'app_problem',
      'Report an issue' => 'report_issue',
      _ => 'other',
    };

/// Builds the place_order RPC payload. Pure function (unit-tested).
/// Money is deliberately NOT sent — the server computes totals.
Map<String, dynamic> buildPlaceOrderPayload({
  required CustomerProfile customer,
  required PaymentMethod paymentMethod,
  required List<CartItem> items,
  String? utr,
  String note = '',
  String? clientOrderCode,
}) {
  return {
    'p_customer_name': customer.name.trim(),
    'p_customer_phone': Validators.normalizePhone(customer.phone),
    'p_address_line': customer.address.trim(),
    'p_landmark':
        customer.landmark.trim().isEmpty ? null : customer.landmark.trim(),
    'p_city': null,
    'p_pincode': customer.pincode.trim(),
    'p_delivery_note': note.trim().isEmpty ? null : note.trim(),
    'p_payment_method': paymentMethod == PaymentMethod.upi ? 'upi' : 'cod',
    'p_utr':
        paymentMethod == PaymentMethod.upi ? utr?.trim().toUpperCase() : null,
    'p_items': [
      for (final item in items)
        {
          'product_slug': item.productId,
          'pack_label': item.packLabel,
          'quantity': item.qty,
        },
    ],
    'p_client_order_code': clientOrderCode,
  };
}

Map<String, dynamic> buildFeedbackPayload(
  FeedbackEntry entry, {
  CustomerProfile? customer,
}) {
  return {
    'p_rating': entry.rating == 0 ? null : entry.rating,
    'p_category': feedbackCategoryCode(entry.category),
    'p_message': entry.message,
    'p_order_code': entry.orderId.trim().isEmpty ? null : entry.orderId.trim(),
    'p_customer_name':
        (customer?.name.trim().isEmpty ?? true) ? null : customer!.name.trim(),
    'p_customer_phone': (customer?.phone.trim().isEmpty ?? true)
        ? null
        : Validators.normalizePhone(customer!.phone),
  };
}

/// Parses catalogue rows into Products. Pure function (unit-tested).
/// Falls back to bundled image/description when a row field is empty.
List<Product> parseCatalogue({
  required List<dynamic> categoryRows,
  required List<dynamic> productRows,
  required List<dynamic> variantRows,
}) {
  final categoryName = <String, String>{
    for (final r in categoryRows)
      (r as Map)['id'].toString(): (r)['name'].toString(),
  };
  final variantsByProduct = <String, List<Map>>{};
  for (final r in variantRows) {
    final row = Map<String, dynamic>.from(r as Map);
    variantsByProduct
        .putIfAbsent(row['product_id'].toString(), () => [])
        .add(row);
  }

  final products = <Product>[];
  for (final r in productRows) {
    final row = Map<String, dynamic>.from(r as Map);
    final slug = row['slug'].toString();
    final bundled = productById(slug);
    final variants = variantsByProduct[row['id'].toString()] ?? [];
    variants.sort((a, b) => ((a['sort_order'] as num?) ?? 0)
        .compareTo((b['sort_order'] as num?) ?? 0));
    final packs = [
      for (final v in variants)
        PackOption(
          v['pack_label'].toString(),
          paiseToRupees((v['price_paise'] as num).toInt()),
          mrp: v['mrp_paise'] == null
              ? null
              : paiseToRupees((v['mrp_paise'] as num).toInt()),
          variantId: v['id'].toString(),
        ),
    ];
    if (packs.isEmpty) continue; // never show a product with no packs
    String text(String key, String fallback) {
      final v = row[key];
      return v is String && v.trim().isNotEmpty ? v : fallback;
    }

    final localName = text('local_name', bundled?.localName ?? '');
    products.add(Product(
      id: slug,
      name: text('name', bundled?.name ?? slug),
      localName: localName,
      category: categoryName[row['category_id'].toString()] ??
          bundled?.category ??
          'Oils',
      description: text('description', bundled?.description ?? ''),
      usage: text('usage_info', bundled?.usage ?? ''),
      storage: text('storage_info', bundled?.storage ?? ''),
      image:
          text('image_asset', bundled?.image ?? 'assets/images/logo_mark.png'),
      sku: text('sku', bundled?.sku ?? ''),
      pricePending: bundled?.pricePending ??
          localName.toLowerCase().contains('price to confirm'),
      available: slug == 'biyyam_rice' ? false : (bundled?.available ?? true),
      packs: packs,
    ));
  }
  // Stable, sensible order: oils first, then combos, pallilu,
  // karampodi, rice — whatever sort_order values the database has.
  const rank = {
    'Oils': 0,
    'Combos': 1,
    'Pallilu': 2,
    'Karampodi': 3,
    'Powders': 4,
    'Flours': 5,
    'Grains': 6,
    'Rice': 7
  };
  final bundledOrder = {
    for (var i = 0; i < kCatalog.length; i++) kCatalog[i].id: i
  };
  products.sort((a, b) {
    final r = (rank[a.category] ?? 9).compareTo(rank[b.category] ?? 9);
    if (r != 0) return r;
    return (bundledOrder[a.id] ?? 99).compareTo(bundledOrder[b.id] ?? 99);
  });
  return products;
}

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  bool get configured => AppConfig.supabaseConfigured;
  bool _initialized = false;

  /// Call once from main(). No-op (and never throws) when unconfigured.
  Future<void> init() async {
    if (!configured || _initialized) return;
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
      );
      _initialized = true;
    } catch (_) {
      _initialized = false; // app continues in local mode
    }
  }

  SupabaseClient? get _client =>
      configured && _initialized ? Supabase.instance.client : null;

  static const _timeout = Duration(seconds: 10);

  /// Live catalogue + settings, or null on any failure (caller falls
  /// back to cache, then to the bundled catalogue).
  Future<(List<Product>, RemoteSettings)?> fetchCatalogueAndSettings() async {
    final client = _client;
    if (client == null) return null;
    try {
      final categories = await client
          .from('categories')
          .select('id, slug, name, sort_order')
          .eq('is_active', true)
          .order('sort_order')
          .timeout(_timeout);
      final products = await client
          .from('products')
          .select(
              'id, category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order')
          .eq('is_active', true)
          .order('sort_order')
          .timeout(_timeout);
      final variants = await client
          .from('product_variants')
          .select(
              'id, product_id, pack_label, price_paise, mrp_paise, sku, sort_order')
          .eq('is_active', true)
          .order('sort_order')
          .timeout(_timeout);
      final settings = await client
          .from('app_settings')
          .select('key, value')
          .timeout(_timeout);

      final parsed = parseCatalogue(
        categoryRows: categories,
        productRows: products,
        variantRows: variants,
      );
      if (parsed.isEmpty) return null;
      return (parsed, RemoteSettings.fromRows(settings));
    } catch (_) {
      return null;
    }
  }

  /// Places the order on the server. Distinguishes a server REJECTION
  /// (validation/UTR/rate-limit — customer must be told, never shown a
  /// fake success) from UNAVAILABLE (offline/timeout — local fallback
  /// labelled as such is acceptable).
  Future<PlaceOrderResult> placeOrder(Map<String, dynamic> payload) async {
    final client = _client;
    if (client == null) return const PlaceOrderUnavailable();
    try {
      final result = await _placeOrderRpc(client, payload).timeout(_timeout);
      final rows = result as List;
      if (rows.isEmpty) return const PlaceOrderUnavailable();
      return PlaceOrderSuccess(Map<String, dynamic>.from(rows.first as Map));
    } on PostgrestException catch (e) {
      return PlaceOrderRejected(friendlyOrderError(e.message));
    } catch (_) {
      return const PlaceOrderUnavailable();
    }
  }

  Future<dynamic> _placeOrderRpc(
      dynamic client, Map<String, dynamic> payload) async {
    final v2 = <String, dynamic>{
      'p_request_id': payload['p_request_id'],
      'p_customer_name': payload['p_customer_name'],
      'p_customer_phone': payload['p_customer_phone'],
      'p_address_line': payload['p_address_line'],
      'p_landmark': payload['p_landmark'],
      'p_pincode': payload['p_pincode'],
      'p_delivery_note': payload['p_delivery_note'],
      'p_payment_method': payload['p_payment_method'],
      'p_utr': payload['p_utr'],
      'p_items': payload['p_items'],
      'p_quote_id': payload['p_quote_id'],
      'p_payment_proof_path': payload['p_payment_proof_path'],
    };
    try {
      return await client.rpc('place_order_v2', params: v2);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' && v2['p_payment_proof_path'] != null) {
        // Migration 008 not run yet: retry without proof path.
        final older = Map<String, dynamic>.from(v2)
          ..remove('p_payment_proof_path');
        return client.rpc('place_order_v2', params: older);
      }
      if (e.code == 'PGRST202') {
        // Migration 003 not run yet: legacy RPC (UTR mandatory there).
        final legacy = Map<String, dynamic>.from(payload)
          ..remove('p_request_id');
        return client.rpc('place_order', params: legacy);
      }
      rethrow;
    }
  }

  /// Uploads the UPI payment screenshot to the private payment-proofs
  /// bucket under the quote id. Returns the storage path, or null.
  Future<String?> uploadPaymentProof(String quoteId, Uint8List bytes) async {
    final client = _client;
    if (client == null) return null;
    try {
      final name =
          '${DateTime.now().microsecondsSinceEpoch}-${bytes.length}.jpg';
      final path = '$quoteId/$name';
      await client.storage
          .from('payment-proofs')
          .uploadBinary(
            path,
            bytes,
            fileOptions:
                const FileOptions(contentType: 'image/jpeg', upsert: false),
          )
          .timeout(_timeout);
      return path;
    } catch (_) {
      return null;
    }
  }

  /// Server quote before UPI payment: reserved order code + totals.
  Future<Map<String, dynamic>?> quoteOrder(
      List<Map<String, dynamic>> items, String paymentMethod) async {
    final client = _client;
    if (client == null) return null;
    try {
      final result = await client.rpc('quote_order', params: {
        'p_items': items,
        'p_payment_method': paymentMethod,
      }).timeout(_timeout);
      final rows = result as List;
      if (rows.isEmpty) return null;
      return Map<String, dynamic>.from(rows.first as Map);
    } catch (_) {
      return null;
    }
  }

  Future<bool> submitFeedback(Map<String, dynamic> payload) async {
    final client = _client;
    if (client == null) return false;
    try {
      await client.rpc('submit_feedback', params: payload).timeout(_timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Customer withdraws (cancels) their own order: order code + phone,
  /// only while placed/confirmed. Returns the server row, or a friendly
  /// error string. Migration 005 adds customer_withdraw_order.
  Future<(Map<String, dynamic>?, String?)> withdrawOrder(
      String orderCode, String phone) async {
    final client = _client;
    if (client == null) return (null, 'No connection. Please try again.');
    try {
      final result = await client.rpc('customer_withdraw_order', params: {
        'p_order_code': orderCode,
        'p_phone': Validators.normalizePhone(phone),
      }).timeout(_timeout);
      final rows = result as List;
      if (rows.isEmpty) return (null, 'Order not found.');
      return (Map<String, dynamic>.from(rows.first as Map), null);
    } on PostgrestException catch (e) {
      final m = e.message;
      if (m.contains('CANNOT_WITHDRAW')) {
        return (
          null,
          'This order is already being packed or delivered. Please call customer support to cancel.'
        );
      }
      if (m.contains('ORDER_NOT_FOUND')) return (null, 'Order not found.');
      if (e.code == 'PGRST202') {
        return (
          null,
          'Withdraw is not switched on yet. Please call customer support to cancel this order.'
        );
      }
      return (null, 'Could not withdraw. Please call customer support.');
    } catch (_) {
      return (null, 'No connection. Please try again.');
    }
  }

  /// Status refresh by order code + phone (guest-safe RPC).
  Future<Map<String, dynamic>?> fetchOrderStatus(
      String orderCode, String phone) async {
    final client = _client;
    if (client == null) return null;
    try {
      final result = await client.rpc('get_order_status', params: {
        'p_order_code': orderCode,
        'p_phone': Validators.normalizePhone(phone),
      }).timeout(_timeout);
      final rows = result as List;
      if (rows.isEmpty) return null;
      return Map<String, dynamic>.from(rows.first as Map);
    } catch (_) {
      return null;
    }
  }
}
