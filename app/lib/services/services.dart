import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../models/models.dart';

/// ---------- Money ----------
/// Indian grouping: 1599 -> ₹1,599 · 175000 -> ₹1,75,000
String formatInr(int rupees) {
  final s = rupees.abs().toString();
  String grouped;
  if (s.length <= 3) {
    grouped = s;
  } else {
    final tail = s.substring(s.length - 3);
    var head = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (head.length > 2) {
      parts.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    if (head.isNotEmpty) parts.insert(0, head);
    grouped = '${parts.join(',')},$tail';
  }
  return '${rupees < 0 ? '-' : ''}₹$grouped';
}

/// Paise <-> rupees (Supabase stores money as paise integers).
int rupeesToPaise(int rupees) => rupees * 100;
int paiseToRupees(int paise) => (paise / 100).round();

/// ---------- Pricing rules ----------
/// Defaults come from AppConfig; when Supabase is configured the
/// controller passes live app_settings values instead. The server
/// always recomputes totals in place_order() — these are display only.
class Pricing {
  static int deliveryFeeFor(
    int subtotal, {
    int fee = AppConfig.deliveryFee,
    int freeAbove = AppConfig.freeDeliveryAbove,
  }) {
    return 0; // Delivery is FREE for every order
  }

  static bool meetsMinimum(int subtotal,
          {int minimum = AppConfig.minimumOrder}) =>
      subtotal >= minimum;

  static int amountToFreeDelivery(int subtotal,
          {int freeAbove = AppConfig.freeDeliveryAbove}) =>
      subtotal >= freeAbove ? 0 : freeAbove - subtotal;
}

/// ---------- Validation ----------
class Validators {
  /// Accepts 9876543210, +91 98765 43210, 09876543210.
  static String? phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[\s\-()]'), '');
    final normalized = digits.startsWith('+91')
        ? digits.substring(3)
        : digits.startsWith('91') && digits.length == 12
            ? digits.substring(2)
            : digits.startsWith('0') && digits.length == 11
                ? digits.substring(1)
                : digits;
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(normalized)) {
      return 'Enter a valid 10-digit mobile number';
    }
    return null;
  }

  static String normalizePhone(String value) {
    final digits = value.replaceAll(RegExp(r'[\s\-()]'), '');
    if (digits.startsWith('+91')) return digits.substring(3);
    if (digits.startsWith('91') && digits.length == 12) {
      return digits.substring(2);
    }
    if (digits.startsWith('0') && digits.length == 11) {
      return digits.substring(1);
    }
    return digits;
  }

  static String? pincode(String? value) {
    if (!RegExp(r'^[1-9]\d{5}$').hasMatch((value ?? '').trim())) {
      return 'Enter a valid 6-digit pincode';
    }
    return null;
  }

  static String? name(String? value) =>
      (value ?? '').trim().length < 2 ? 'Enter your name' : null;

  static String? address(String? value) => (value ?? '').trim().length < 10
      ? 'Enter your full address (house, street, area)'
      : null;

  /// UTR / transaction reference from the UPI app (usually 12 digits,
  /// some apps show longer alphanumeric references).
  static String? utr(String? value) {
    final v = (value ?? '').trim();
    if (!RegExp(r'^[A-Za-z0-9]{8,24}$').hasMatch(v)) {
      return 'Enter the UTR / transaction ID from your UPI app';
    }
    return null;
  }
}

/// ---------- Order IDs ----------
class OrderIds {
  /// MF-20261220-0042
  static String format(DateTime date, int sequence) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final seq = sequence.toString().padLeft(4, '0');
    return 'MF-$y$m$d-$seq';
  }
}

/// ---------- UPI ----------
/// v1: customer pays to the company UPI ID and shares the UTR; the
/// company verifies manually. To add a real gateway later
/// (Razorpay/Cashfree + server webhook), implement [PaymentGateway]
/// and swap it in checkout — no checkout rewrite, no secret keys in app.
abstract class PaymentGateway {
  Future<bool> startPayment(Order order);
}

class UpiService {
  /// Dynamic UPI URI: exact amount + Order ID as the payment note.
  /// Used both for the QR code and the "Pay via UPI app" button.
  static String buildUri({
    required String vpa,
    required String payeeName,
    required int amountRupees,
    required String orderId,
  }) {
    final params = {
      'pa': vpa,
      'pn': payeeName,
      'am': amountRupees.toStringAsFixed(2),
      'cu': 'INR',
      'tn': orderId,
    };
    final query = params.entries
        .map((e) =>
            '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    return 'upi://pay?$query';
  }

  static Future<bool> openUpiApp(String uri) async {
    try {
      return await launchUrl(Uri.parse(uri),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

/// ---------- WhatsApp ----------
class WhatsAppService {
  static String buildOrderMessage(Order o) {
    final b = StringBuffer();
    b.writeln('Namaste Mahidhara Farms, I placed an order.');
    b.writeln('Order: ${o.id}');
    b.writeln('Date: ${_dateTime(o.createdAt)}');
    b.writeln('');
    b.writeln('Customer: ${o.customer.name}');
    b.writeln('Phone: ${o.customer.phone}');
    b.writeln('Address: ${o.customer.address}');
    if (o.customer.landmark.trim().isNotEmpty) {
      b.writeln('Landmark: ${o.customer.landmark}');
    }
    b.writeln('Pincode: ${o.customer.pincode}');
    b.writeln('');
    b.writeln('Items:');
    for (final item in o.items) {
      b.writeln(
          '- ${item.name} (${item.packLabel}) x ${item.qty} = ${formatInr(item.lineTotal)}');
    }
    b.writeln('');
    b.writeln('Subtotal: ${formatInr(o.subtotal)}');
    b.writeln(
        'Delivery: ${o.deliveryFee == 0 ? 'FREE' : formatInr(o.deliveryFee)}');
    b.writeln('Total: ${formatInr(o.total)}');
    b.writeln('');
    if (o.paymentMethod == PaymentMethod.upi) {
      b.writeln('Payment: UPI paid. Screenshot attached in this chat.');
      if ((o.utr ?? '').isNotEmpty) b.writeln('UTR: ${o.utr}');
      b.writeln('Please check and confirm my order.');
    } else {
      b.writeln('Payment: Cash on Delivery');
      b.writeln('Please confirm my order.');
    }
    if (o.note.trim().isNotEmpty) {
      b.writeln('');
      b.writeln('Note: ${o.note}');
    }
    return b.toString().trim();
  }

  static String buildFeedbackMessage(FeedbackEntry f) {
    final b = StringBuffer();
    b.writeln('${f.category} — ${AppConfig.companyName}');
    if (f.rating > 0) b.writeln('Rating: ${f.rating}/5');
    if (f.orderId.trim().isNotEmpty) b.writeln('Order ID: ${f.orderId}');
    b.writeln('');
    b.writeln(f.message);
    return b.toString().trim();
  }

  static String buildGeneralMessage(String text) =>
      'Hello ${AppConfig.companyName}, $text';

  /// wa.me deep link. NOTE: this opens WhatsApp with the message
  /// pre-filled — the customer taps Send. Fully automatic sending
  /// needs the WhatsApp Business API + a backend (future phase).
  static Uri waMeUri(String number, String message) {
    final digits = number.replaceAll(RegExp(r'\D'), '');
    return Uri.parse(
        'https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
  }

  /// Returns false when the number is still a placeholder or WhatsApp
  /// cannot be opened — caller then shows Copy/Share fallback.
  static Future<bool> openWhatsApp(String message) async {
    if (!AppConfig.whatsappConfigured) return false;
    try {
      return await launchUrl(
        waMeUri(AppConfig.effectiveOperationsNumber, message),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  static Future<bool> callOperations() =>
      callNumber(AppConfig.effectiveOperationsNumber);

  /// Opens WhatsApp chat with [number] — no pre-filled message.
  /// Support buttons use this; placing an order never opens WhatsApp
  /// by itself (owner decision 2026-12-30).
  static Future<bool> openWhatsAppChat(String number) async {
    final n = number.replaceAll(RegExp(r'\D'), '');
    if (n.length < 10) return false;
    try {
      return await launchUrl(Uri.parse('https://wa.me/$n'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Direct phone call to [number] (digits with country code).
  static Future<bool> callNumber(String number) async {
    final n = number.replaceAll(RegExp(r'\D'), '');
    if (n.length < 10) return false;
    try {
      return await launchUrl(Uri.parse('tel:+$n'));
    } catch (_) {
      return false;
    }
  }

  static String _dateTime(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    var hour = d.hour % 12;
    if (hour == 0) hour = 12;
    final ampm = d.hour < 12 ? 'AM' : 'PM';
    return '${two(d.day)}/${two(d.month)}/${d.year}, '
        '$hour:${two(d.minute)} $ampm';
  }
}

/// ---------- Storage + repositories ----------
/// Repository interfaces: swap the local implementations for
/// Supabase/Firebase later without touching screens/controllers.
abstract class OrderRepository {
  Future<List<Order>> loadOrders();
  Future<void> saveOrders(List<Order> orders);
  Future<int> nextOrderSequence(DateTime date);
}

abstract class FeedbackRepository {
  Future<List<FeedbackEntry>> loadFeedback();
  Future<void> saveFeedback(List<FeedbackEntry> entries);
}

abstract class ProfileRepository {
  Future<CustomerProfile?> loadProfile();
  Future<void> saveProfile(CustomerProfile profile);
}

abstract class CartRepository {
  Future<List<CartItem>> loadCart();
  Future<void> saveCart(List<CartItem> items);
}

class LocalStore
    implements
        OrderRepository,
        FeedbackRepository,
        ProfileRepository,
        CartRepository {
  static const _kCart = 'mf_cart_v1';
  static const _kOrders = 'mf_orders_v1';
  static const _kFeedback = 'mf_feedback_v1';
  static const _kProfile = 'mf_profile_v1';
  static const _kOnboarding = 'mf_onboarding_seen_v1';
  static const _kSeqPrefix = 'mf_order_seq_';
  static const _kCatalogCache = 'mf_catalog_cache_v1';
  static const _kSettingsCache = 'mf_settings_cache_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<void> saveCatalogCache(String json) async =>
      (await _prefs).setString(_kCatalogCache, json);

  Future<String?> loadCatalogCache() async =>
      (await _prefs).getString(_kCatalogCache);

  Future<void> saveSettingsCache(String json) async =>
      (await _prefs).setString(_kSettingsCache, json);

  Future<String?> loadSettingsCache() async =>
      (await _prefs).getString(_kSettingsCache);

  Future<bool> onboardingSeen() async =>
      (await _prefs).getBool(_kOnboarding) ?? false;

  Future<void> setOnboardingSeen() async =>
      (await _prefs).setBool(_kOnboarding, true);

  @override
  Future<List<CartItem>> loadCart() async {
    final raw = (await _prefs).getString(_kCart);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveCart(List<CartItem> items) async => (await _prefs)
      .setString(_kCart, jsonEncode(items.map((e) => e.toJson()).toList()));

  @override
  Future<List<Order>> loadOrders() async {
    final raw = (await _prefs).getString(_kOrders);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Order.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveOrders(List<Order> orders) async => (await _prefs)
      .setString(_kOrders, jsonEncode(orders.map((e) => e.toJson()).toList()));

  @override
  Future<int> nextOrderSequence(DateTime date) async {
    final prefs = await _prefs;
    final key =
        '$_kSeqPrefix${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
    final next = (prefs.getInt(key) ?? 0) + 1;
    await prefs.setInt(key, next);
    return next;
  }

  @override
  Future<List<FeedbackEntry>> loadFeedback() async {
    final raw = (await _prefs).getString(_kFeedback);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) =>
              FeedbackEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveFeedback(List<FeedbackEntry> entries) async =>
      (await _prefs).setString(
          _kFeedback, jsonEncode(entries.map((e) => e.toJson()).toList()));

  @override
  Future<CustomerProfile?> loadProfile() async {
    final raw = (await _prefs).getString(_kProfile);
    if (raw == null) return null;
    try {
      return CustomerProfile.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveProfile(CustomerProfile profile) async =>
      (await _prefs).setString(_kProfile, jsonEncode(profile.toJson()));
}
