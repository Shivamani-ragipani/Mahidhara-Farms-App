import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:convert';
import 'dart:math';

import '../config/app_config.dart';
import '../data/catalog.dart';
import '../i18n/app_strings.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../services/supabase_service.dart';

class AppController extends GetxController {
  AppController({LocalStore? store}) : store = store ?? LocalStore();

  final LocalStore store;

  final RxList<CartItem> cart = <CartItem>[].obs;
  final RxList<Order> orders = <Order>[].obs;
  final RxList<FeedbackEntry> feedback = <FeedbackEntry>[].obs;
  final Rx<CustomerProfile> profile = CustomerProfile().obs;
  final RxBool loaded = false.obs;
  final RxInt tabIndex = 0.obs;
  final RxString searchQuery = ''.obs;

  /// App language: 'en' default, 'te' Telugu, 'hi' Hindi. Saved on phone.
  final RxString language = 'en'.obs;
  String tr(String key) => AppStrings.t(language.value, key);
  String productName(Product p) =>
      AppStrings.productName(language.value, p.id, p.name);
  String productDesc(Product p) =>
      AppStrings.productDesc(language.value, p.id, p.description);

  Future<void> setLanguage(String lang) async {
    if (!AppStrings.languages.contains(lang)) lang = 'en';
    language.value = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mf_language_v1', lang);
  }

  /// T button: English -> Telugu -> Hindi -> English.
  Future<void> cycleLanguage() {
    final next = switch (language.value) {
      'en' => 'te',
      'te' => 'hi',
      _ => 'en',
    };
    return setLanguage(next);
  }

  final RxString category = 'All'.obs;

  /// Incremented on every add-to-cart so the badge can bounce.
  final RxInt cartPulse = 0.obs;

  /// Live catalogue (Supabase when configured, else bundled). The
  /// bundled list in data/catalog.dart is always the fallback.
  final RxList<Product> products = List<Product>.of(kCatalog).obs;
  final Rx<RemoteSettings> settings = const RemoteSettings().obs;

  /// Where the catalogue on screen came from — shown honestly in UI.
  final RxString catalogueSource = 'Bundled catalogue'.obs;
  final RxBool syncing = false.obs;

  bool get supabaseConfigured => AppConfig.supabaseConfigured;

  /// Test seam: unit tests disable server orders (no network).
  bool useServerOrders = true;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLang = prefs.getString('mf_language_v1');
    if (savedLang != null && AppStrings.languages.contains(savedLang)) {
      language.value = savedLang;
    }
    cart.assignAll(await store.loadCart());
    orders.assignAll(await store.loadOrders());
    feedback.assignAll(await store.loadFeedback());
    final saved = await store.loadProfile();
    if (saved != null) profile.value = saved;
    await _loadCachedCatalogue();
    loaded.value = true;
    // Network sync starts after the first frame so cold start stays fast.
    // Ordering never waits for it.
    if (supabaseConfigured) {
      WidgetsBinding.instance.addPostFrameCallback((_) => loadPublished());
    }
  }

  Future<void> _loadCachedCatalogue() async {
    try {
      final catalogJson = await store.loadCatalogCache();
      if (catalogJson != null) {
        final cached = (jsonDecode(catalogJson) as List)
            .map((e) => Product.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (cached.isNotEmpty) {
          products.assignAll(cached);
          catalogueSource.value = 'Saved catalogue';
        }
      }
      final settingsJson = await store.loadSettingsCache();
      if (settingsJson != null) {
        _applySettings(RemoteSettings.fromJson(
            Map<String, dynamic>.from(jsonDecode(settingsJson) as Map)));
      }
    } catch (_) {
      // Corrupt cache -> bundled catalogue stays.
    }
  }

  void _applySettings(RemoteSettings remote) {
    settings.value = remote;
    AppConfig.remoteWhatsappNumber = remote.whatsappNumber;
    AppConfig.remoteOperationsWhatsappNumber = remote.operationsWhatsappNumber;
    AppConfig.remoteUpiId = remote.upiId;
    AppConfig.remoteSupport1Name = remote.support1Name;
    AppConfig.remoteSupport1Number = remote.support1Number;
    AppConfig.remoteSupport2Name = remote.support2Name;
    AppConfig.remoteSupport2Number = remote.support2Number;
    AppConfig.remoteSupportTimings = remote.supportTimings;
  }

  /// Fetches live catalogue/settings when Supabase is configured.
  /// Any failure keeps cache/bundled data — never blocks ordering.
  Future<void> loadPublished() async {
    if (!supabaseConfigured || syncing.value) return;
    syncing.value = true;
    try {
      final result = await SupabaseService.instance.fetchCatalogueAndSettings();
      if (result != null) {
        final (liveProducts, liveSettings) = result;
        products.assignAll(liveProducts);
        refreshCartPrices();
        _applySettings(liveSettings);
        catalogueSource.value = 'Live catalogue';
        await store.saveCatalogCache(
            jsonEncode(liveProducts.map((p) => p.toJson()).toList()));
        await store.saveSettingsCache(jsonEncode(liveSettings.toJson()));
      }
    } catch (_) {
      // Offline / paused free project -> fallback already in place.
    } finally {
      syncing.value = false;
    }
  }

  Product? lookupProduct(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return productById(id);
  }

  // ---------- Catalogue filtering ----------
  List<Product> get visibleProducts {
    final q = searchQuery.value.trim().toLowerCase();
    return products.where((p) {
      final inCategory =
          category.value == 'All' || p.category == category.value;
      if (!inCategory) return false;
      if (q.isEmpty) return true;
      final haystack = '${p.name} ${p.localName} ${p.category} ${p.description}'
          .toLowerCase();
      return q.split(RegExp(r'\s+')).every(haystack.contains);
    }).toList();
  }

  // ---------- Cart ----------
  int get cartCount => cart.fold(0, (sum, i) => sum + i.qty);
  int get subtotal => cart.fold(0, (sum, i) => sum + i.lineTotal);
  int get deliveryFee => Pricing.deliveryFeeFor(
        subtotal,
        fee: settings.value.deliveryFeeRupees,
        freeAbove: settings.value.freeDeliveryAboveRupees,
      );
  int get total => subtotal + deliveryFee;
  int get amountToFreeDelivery => Pricing.amountToFreeDelivery(
        subtotal,
        freeAbove: settings.value.freeDeliveryAboveRupees,
      );

  /// True when the cart includes a product whose price is still a
  /// placeholder (Biyyam) — shown honestly in the cart summary.
  bool get cartHasPricePending =>
      cart.any((i) => lookupProduct(i.productId)?.pricePending ?? false);

  CartItem? cartItemFor(String productId, String packLabel) {
    for (final i in cart) {
      if (i.productId == productId && i.packLabel == packLabel) return i;
    }
    return null;
  }

  /// Matches the database limit (order_items quantity 1–99 and the
  /// place_order RPC), so a cart can never be rejected server-side
  /// for quantity.
  static const int maxQtyPerItem = 99;

  void addToCart(Product product, PackOption pack, {int qty = 1}) {
    if (!product.available) return; // NOT Available products cannot be ordered
    final existing = cartItemFor(product.id, pack.label);
    if (existing != null) {
      existing.qty = (existing.qty + qty).clamp(1, maxQtyPerItem);
      existing.price = pack.price;
      cart.refresh();
    } else {
      cart.add(CartItem(
        productId: product.id,
        packLabel: pack.label,
        price: pack.price,
        qty: qty.clamp(1, maxQtyPerItem),
      ));
    }
    cartPulse.value++;
    _persistCart();
  }

  void setQty(CartItem item, int qty) {
    if (qty <= 0) {
      cart.remove(item);
    } else {
      item.qty = qty.clamp(1, maxQtyPerItem);
      cart.refresh();
    }
    _persistCart();
  }

  /// After a live catalogue sync, refresh cart price snapshots so the
  /// totals on screen match what the server will charge.
  void refreshCartPrices() {
    var changed = false;
    for (final item in cart) {
      final product = lookupProduct(item.productId);
      if (product == null) continue;
      for (final pack in product.packs) {
        if (pack.label == item.packLabel && pack.price != item.price) {
          item.price = pack.price;
          changed = true;
        }
      }
    }
    if (changed) {
      cart.refresh();
      _persistCart();
    }
  }

  void removeFromCart(CartItem item) {
    cart.remove(item);
    _persistCart();
  }

  void clearCart() {
    cart.clear();
    _persistCart();
  }

  Future<void> _persistCart() => store.saveCart(cart.toList());

  // ---------- Profile ----------
  Future<void> saveProfile(CustomerProfile p) async {
    profile.value = p;
    await store.saveProfile(p);
  }

  // ---------- Orders ----------
  /// Creates the order, saves it on device and clears the cart.
  /// UPI orders are saved as "Payment Verification Pending" — never
  /// auto-marked paid. The company verifies the payment screenshot.
  /// Reserves an Order ID before UPI payment so the QR/payment note can
  /// carry it. Abandoning payment just leaves a gap in the sequence.
  Future<String> reserveOrderId() async {
    final now = DateTime.now();
    return OrderIds.format(now, await store.nextOrderSequence(now));
  }

  bool _placingOrder = false;
  String? _pendingRequestId;
  String get pendingRequestId => _pendingRequestId ??= newRequestId();
  String get _cartHash =>
      cart.map((i) => '${i.productId}|${i.packLabel}|${i.qty}').join(';');

  /// F2/F3: request id persisted with cart hash; cart change = new id.
  Future<String> persistedRequestId() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString('pending_request_id');
    final savedHash = prefs.getString('pending_cart_hash');
    if (savedId != null && savedHash == _cartHash) {
      return _pendingRequestId = savedId;
    }
    final id = newRequestId();
    await prefs.setString('pending_request_id', id);
    await prefs.setString('pending_cart_hash', _cartHash);
    return _pendingRequestId = id;
  }

  Future<void> _clearPersistedRequestId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pending_request_id');
    await prefs.remove('pending_cart_hash');
  }

  static String newRequestId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-'
        '${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
  }

  /// F1: server quote first — QR code/total come from the server.
  Future<Map<String, dynamic>?> quoteUpi() =>
      SupabaseService.instance.quoteOrder(
        cart
            .map((i) => {
                  'product_slug': i.productId,
                  'pack_label': i.packLabel,
                  'quantity': i.qty
                })
            .toList(),
        'upi',
      );

  Future<Order> placeOrder({
    required CustomerProfile customer,
    required PaymentMethod paymentMethod,
    String? utr,
    String note = '',
    String? presetId,
    String? quoteId,
    String? paymentProofPath,
  }) async {
    if (_placingOrder) {
      throw const OrderRejectedException(
          'Your order is already being placed. Please wait.');
    }
    _placingOrder = true;
    try {
      return await _placeOrder(
        customer: customer,
        paymentMethod: paymentMethod,
        utr: utr,
        note: note,
        presetId: presetId,
        quoteId: quoteId,
        paymentProofPath: paymentProofPath,
      );
    } finally {
      _placingOrder = false;
    }
  }

  Future<Order> _placeOrder({
    required CustomerProfile customer,
    required PaymentMethod paymentMethod,
    String? utr,
    String note = '',
    String? presetId,
    String? quoteId,
    String? paymentProofPath,
  }) async {
    final now = DateTime.now();
    // Idempotency: every order (COD included) carries a stable client
    // code; the server returns the existing order on a retry with the
    // same code + phone instead of creating a duplicate.
    presetId ??= await reserveOrderId();
    final localTotal = total;

    // Server first when configured: totals/status come from Supabase.
    // Any failure falls through to the local order below (labelled
    // 'local' so the customer knows to send it on WhatsApp).
    if (supabaseConfigured && useServerOrders && cart.isNotEmpty) {
      final payload = buildPlaceOrderPayload(
        customer: customer,
        paymentMethod: paymentMethod,
        items: cart.toList(),
        utr: utr,
        note: note,
        clientOrderCode: presetId,
      );
      payload['p_request_id'] = await persistedRequestId();
      payload['p_quote_id'] = quoteId;
      payload['p_payment_proof_path'] = paymentProofPath;
      final result = await SupabaseService.instance.placeOrder(payload);
      if (result is PlaceOrderRejected) {
        // Server said no: honest error, cart intact, no fake success.
        throw OrderRejectedException(result.message);
      }
      if (result is PlaceOrderUnavailable) {
        throw const OrderNotSubmittedException(
            'Not submitted — check your connection and tap Retry. '
            'Your cart is saved.');
      }
      if (result is PlaceOrderSuccess) {
        final row = result.row;
        final order = Order(
          id: row['order_code'].toString(),
          createdAt: now,
          items: _orderItemsSnapshot(),
          subtotal: paiseToRupees((row['subtotal_paise'] as num).toInt()),
          deliveryFee:
              paiseToRupees((row['delivery_fee_paise'] as num).toInt()),
          total: paiseToRupees((row['total_paise'] as num).toInt()),
          paymentMethod: paymentMethod,
          status: paymentStatusLabel(row['payment_status']?.toString()),
          utr: utr,
          customer: customer,
          note: (paymentMethod == PaymentMethod.upi &&
                  !upiAmountReconciles(
                      localTotalRupees: localTotal,
                      serverTotalPaise: (row['total_paise'] as num).toInt()))
              ? '$note\n[AMOUNT MISMATCH: customer asked to pay '
                  'Rs $localTotal, server total differs — verify manually]'
              : note,
          source: 'supabase',
          serverOrderStatus: row['order_status']?.toString(),
          serverPaymentStatus: row['payment_status']?.toString(),
        );
        orders.insert(0, order);
        await store.saveOrders(orders.toList());
        await saveProfile(customer);
        clearCart();
        _pendingRequestId = null;
        await _clearPersistedRequestId();
        return order;
      }
    }

    final items = _orderItemsSnapshot();
    final order = Order(
      id: presetId,
      createdAt: now,
      items: items,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      total: total,
      paymentMethod: paymentMethod,
      status: paymentMethod == PaymentMethod.upi
          ? OrderStatus.paymentVerificationPending
          : OrderStatus.codConfirmationPending,
      utr: utr,
      customer: customer,
      note: note,
    );
    orders.insert(0, order);
    await store.saveOrders(orders.toList());
    await saveProfile(customer);
    clearCart();
    return order;
  }

  List<OrderItem> _orderItemsSnapshot() => cart.map((i) {
        final product = lookupProduct(i.productId);
        return OrderItem(
          productId: i.productId,
          name: product?.name ?? i.productId,
          packLabel: i.packLabel,
          price: i.price,
          qty: i.qty,
        );
      }).toList();

  /// Refreshes one order's status from Supabase (code + phone RPC).
  /// Returns true when the server answered.
  Future<bool> refreshOrderStatus(Order order) async {
    if (!supabaseConfigured) return false;
    final row = await SupabaseService.instance
        .fetchOrderStatus(order.id, order.customer.phone);
    if (row == null) return false;
    final index = orders.indexWhere((o) => o.id == order.id);
    if (index < 0) return false;
    orders[index] = order.copyWith(
      status: paymentStatusLabel(row['payment_status']?.toString()),
      serverOrderStatus: row['order_status']?.toString(),
      serverPaymentStatus: row['payment_status']?.toString(),
    );
    orders.refresh();
    await store.saveOrders(orders.toList());
    return true;
  }

  bool _refreshingOrders = false;

  /// Auto-refresh: pull latest status for every saved order from
  /// Supabase. Safe to call often; concurrent calls are merged.
  Future<void> refreshAllOrders() async {
    if (_refreshingOrders || !supabaseConfigured || orders.isEmpty) return;
    _refreshingOrders = true;
    try {
      final snapshot = orders.toList();
      await Future.wait([
        for (final o in snapshot)
          if (o.isServerSaved) refreshOrderStatus(o),
      ]);
      orders.refresh();
    } catch (_) {
      // Keep showing saved orders; next refresh will retry.
    } finally {
      _refreshingOrders = false;
    }
  }

  /// True while the customer may still withdraw this order in the app
  /// (placed or confirmed, not yet packing/delivered/cancelled).
  bool canWithdraw(Order order) {
    final s = order.serverOrderStatus;
    if (s == 'cancelled' || order.status == 'Withdrawn') return false;
    return s == null || s == 'placed' || s == 'confirmed';
  }

  /// Withdraws (cancels) the customer's own order. Server orders go
  /// through customer_withdraw_order (code + phone); a local-only order
  /// is marked withdrawn on this phone. Returns null on success, else
  /// a friendly error to show. The order is only marked withdrawn
  /// after the server confirms — never fake it.
  Future<String?> withdrawOrder(Order order) async {
    if (!canWithdraw(order)) {
      return 'This order is already being packed or delivered. '
          'Please call customer support to cancel.';
    }
    if (order.isServerSaved && supabaseConfigured && useServerOrders) {
      final (row, error) = await SupabaseService.instance
          .withdrawOrder(order.id, order.customer.phone);
      if (row == null) return error ?? 'Could not withdraw this order.';
    }
    final index = orders.indexWhere((o) => o.id == order.id);
    if (index >= 0) {
      orders[index] = orders[index].copyWith(
        status: 'Withdrawn',
        serverOrderStatus: 'cancelled',
      );
      orders.refresh();
      await store.saveOrders(orders.toList());
    }
    return null;
  }

  /// Adds a past order's items back to the cart at current prices.
  /// Returns how many lines could not be matched to the catalogue.
  int reorder(Order order) {
    var skipped = 0;
    for (final item in order.items) {
      final product = lookupProduct(item.productId);
      PackOption? pack;
      if (product != null) {
        for (final p in product.packs) {
          if (p.label == item.packLabel) pack = p;
        }
      }
      if (product == null || pack == null) {
        skipped++;
      } else {
        addToCart(product, pack, qty: item.qty);
      }
    }
    return skipped;
  }

  // ---------- Feedback ----------
  Future<FeedbackEntry> addFeedback({
    required int rating,
    required String category,
    required String message,
    String orderId = '',
  }) async {
    var entry = FeedbackEntry(
      id: 'FB-${DateTime.now().millisecondsSinceEpoch}',
      createdAt: DateTime.now(),
      rating: rating,
      category: category,
      message: message,
      orderId: orderId,
    );
    if (supabaseConfigured) {
      final sent = await SupabaseService.instance.submitFeedback(
        buildFeedbackPayload(entry, customer: profile.value),
      );
      if (sent) {
        entry = FeedbackEntry(
          id: entry.id,
          createdAt: entry.createdAt,
          rating: entry.rating,
          category: entry.category,
          message: entry.message,
          orderId: entry.orderId,
          source: 'supabase',
        );
      }
    }
    feedback.insert(0, entry);
    await store.saveFeedback(feedback.toList());
    return entry;
  }
}

/// Server rejected the order; message is safe to show the customer.
class OrderRejectedException implements Exception {
  const OrderRejectedException(this.message);
  final String message;
  @override
  String toString() => message;
}

class OrderNotSubmittedException implements Exception {
  const OrderNotSubmittedException(this.message);
  final String message;
  @override
  String toString() => message;
}
