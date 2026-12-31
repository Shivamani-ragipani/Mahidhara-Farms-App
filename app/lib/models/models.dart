// Plain data models. Prices are whole rupees (int) everywhere.

class PackOption {
  final String label; // e.g. '1 L', '500 g'
  final int price; // rupees (selling price)
  final int? mrp; // rupees, only when the company lists one
  final String? variantId; // Supabase product_variants.id when synced
  const PackOption(this.label, this.price, {this.mrp, this.variantId});

  int? get discountPercent => (mrp != null && mrp! > price)
      ? ((mrp! - price) * 100 / mrp!).round()
      : null;

  Map<String, dynamic> toJson() =>
      {'label': label, 'price': price, 'mrp': mrp, 'variantId': variantId};

  factory PackOption.fromJson(Map<String, dynamic> j) => PackOption(
        j['label'] as String,
        (j['price'] as num).toInt(),
        mrp: (j['mrp'] as num?)?.toInt(),
        variantId: j['variantId'] as String?,
      );
}

class Product {
  final String id;
  final String name;
  final String localName; // Telugu name shown as subtitle
  final String category; // Oils / Pallilu / Karampodi / Rice
  final String description;
  final String usage;
  final String storage;
  final String image; // bundled asset path
  final List<PackOption> packs;
  final String? tag; // e.g. 'Bestseller' — only when true
  final String? sku; // company SKU from mahidharafarms.com

  /// True when the company has not confirmed this product's price yet
  /// (Biyyam/rice). The UI keeps this visible — never presented as final.
  final bool pricePending;

  /// False = shown as NOT Available, cannot be ordered (Biyyam rice).
  final bool available;

  const Product({
    required this.id,
    required this.name,
    required this.localName,
    required this.category,
    required this.description,
    required this.usage,
    required this.storage,
    required this.image,
    required this.packs,
    this.tag,
    this.sku,
    this.pricePending = false,
    this.available = true,
  });

  int get startingPrice =>
      packs.map((p) => p.price).reduce((a, b) => a < b ? a : b);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'localName': localName,
        'category': category,
        'description': description,
        'usage': usage,
        'storage': storage,
        'image': image,
        'tag': tag,
        'sku': sku,
        'pricePending': pricePending,
        'available': available,
        'packs': packs.map((p) => p.toJson()).toList(),
      };

  factory Product.fromJson(Map<String, dynamic> j) {
    final localName = (j['localName'] ?? '') as String;
    return Product(
      id: j['id'] as String,
      name: j['name'] as String,
      localName: localName,
      category: j['category'] as String,
      description: (j['description'] ?? '') as String,
      usage: (j['usage'] ?? '') as String,
      storage: (j['storage'] ?? '') as String,
      image: j['image'] as String,
      tag: j['tag'] as String?,
      sku: j['sku'] as String?,
      pricePending: j['pricePending'] as bool? ??
          localName.toLowerCase().contains('price to confirm'),
      available:
          j['id'] == 'biyyam_rice' ? false : (j['available'] as bool? ?? true),
      packs: (j['packs'] as List)
          .map((e) => PackOption.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class CartItem {
  final String productId;
  final String packLabel;
  int price; // snapshot when added; refreshed after a live price sync
  int qty;

  CartItem({
    required this.productId,
    required this.packLabel,
    required this.price,
    this.qty = 1,
  });

  String get key => '$productId|$packLabel';
  int get lineTotal => price * qty;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'packLabel': packLabel,
        'price': price,
        'qty': qty,
      };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        productId: j['productId'] as String,
        packLabel: j['packLabel'] as String,
        price: (j['price'] as num).toInt(),
        qty: (j['qty'] as num).toInt(),
      );
}

class CustomerProfile {
  String name;
  String phone;
  String address;
  String pincode;
  String landmark;

  CustomerProfile({
    this.name = '',
    this.phone = '',
    this.address = '',
    this.pincode = '',
    this.landmark = '',
  });

  bool get isComplete =>
      name.trim().isNotEmpty &&
      phone.trim().isNotEmpty &&
      address.trim().isNotEmpty &&
      pincode.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'address': address,
        'pincode': pincode,
        'landmark': landmark,
      };

  factory CustomerProfile.fromJson(Map<String, dynamic> j) => CustomerProfile(
        name: (j['name'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
        address: (j['address'] ?? '') as String,
        pincode: (j['pincode'] ?? '') as String,
        landmark: (j['landmark'] ?? '') as String,
      );
}

/// Snapshot of one ordered line (names/prices frozen at order time).
class OrderItem {
  final String productId;
  final String name;
  final String packLabel;
  final int price;
  final int qty;

  const OrderItem({
    required this.productId,
    required this.name,
    required this.packLabel,
    required this.price,
    required this.qty,
  });

  int get lineTotal => price * qty;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'packLabel': packLabel,
        'price': price,
        'qty': qty,
      };

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        productId: (j['productId'] ?? '') as String,
        name: j['name'] as String,
        packLabel: j['packLabel'] as String,
        price: (j['price'] as num).toInt(),
        qty: (j['qty'] as num).toInt(),
      );
}

enum PaymentMethod { upi, cod }

extension PaymentMethodLabel on PaymentMethod {
  String get label => this == PaymentMethod.upi ? 'UPI' : 'Cash on Delivery';
}

/// Honest order statuses. The app NEVER marks a UPI order "Paid" by
/// itself — the company verifies the payment screenshot and confirms.
class OrderStatus {
  static const String paymentVerificationPending =
      'Payment Verification Pending';
  static const String codConfirmationPending =
      'Order placed — confirmation pending';
}

class Order {
  final String id;
  final DateTime createdAt;
  final List<OrderItem> items;
  final int subtotal;
  final int deliveryFee;
  final int total;
  final PaymentMethod paymentMethod;
  final String status;
  final String? utr;
  final CustomerProfile customer;
  final String note;

  /// 'supabase' when saved on the server, 'local' when only on this
  /// phone (Supabase not configured / offline / paused).
  final String source;
  final String? serverOrderStatus;
  final String? serverPaymentStatus;

  const Order({
    required this.id,
    required this.createdAt,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.paymentMethod,
    required this.status,
    this.utr,
    required this.customer,
    this.note = '',
    this.source = 'local',
    this.serverOrderStatus,
    this.serverPaymentStatus,
  });

  bool get isServerSaved => source == 'supabase';

  /// Customer-safe status text. Old saved orders may still carry the
  /// word "COD" — never show that jargon to customers.
  /// What the customer sees. Always derived from the latest server
  /// order status first, so a delivered order can never still say
  /// "confirmation pending" on the list card.
  String get displayStatus {
    final pay = serverPaymentStatus;
    return switch (serverOrderStatus) {
      'delivered' =>
        pay == 'collected' ? 'Delivered · Cash Collected' : 'Delivered',
      'packing' || 'out_for_delivery' => 'Packing your order',
      'confirmed' =>
        pay == 'verified' ? 'Confirmed · Payment Verified' : 'Confirmed by us',
      'cancelled' => 'Withdrawn',
      'placed' => pay == 'verified'
          ? 'Payment Verified · confirmation pending'
          : status.contains('COD') || pay == 'cod_pending'
              ? 'Order placed — Cash on Delivery, confirmation pending'
              : status,
      _ => status.contains('COD')
          ? 'Order placed — Cash on Delivery, confirmation pending'
          : status,
    };
  }

  Order copyWith({
    String? status,
    String? serverOrderStatus,
    String? serverPaymentStatus,
  }) =>
      Order(
        id: id,
        createdAt: createdAt,
        items: items,
        subtotal: subtotal,
        deliveryFee: deliveryFee,
        total: total,
        paymentMethod: paymentMethod,
        status: status ?? this.status,
        utr: utr,
        customer: customer,
        note: note,
        source: source,
        serverOrderStatus: serverOrderStatus ?? this.serverOrderStatus,
        serverPaymentStatus: serverPaymentStatus ?? this.serverPaymentStatus,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'subtotal': subtotal,
        'deliveryFee': deliveryFee,
        'total': total,
        'paymentMethod': paymentMethod.name,
        'status': status,
        'utr': utr,
        'customer': customer.toJson(),
        'note': note,
        'source': source,
        'serverOrderStatus': serverOrderStatus,
        'serverPaymentStatus': serverPaymentStatus,
      };

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: j['id'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        items: (j['items'] as List)
            .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        subtotal: (j['subtotal'] as num).toInt(),
        deliveryFee: (j['deliveryFee'] as num).toInt(),
        total: (j['total'] as num).toInt(),
        paymentMethod: PaymentMethod.values.firstWhere(
          (e) => e.name == j['paymentMethod'],
          orElse: () => PaymentMethod.cod,
        ),
        status: j['status'] as String,
        utr: j['utr'] as String?,
        customer: CustomerProfile.fromJson(
            Map<String, dynamic>.from(j['customer'] as Map)),
        note: (j['note'] ?? '') as String,
        source: (j['source'] ?? 'local') as String,
        serverOrderStatus: j['serverOrderStatus'] as String?,
        serverPaymentStatus: j['serverPaymentStatus'] as String?,
      );
}

class FeedbackEntry {
  final String id;
  final DateTime createdAt;
  final int rating; // 1–5, 0 = not rated (report)
  final String category;
  final String message;
  final String orderId;
  final String source; // 'supabase' | 'local'

  const FeedbackEntry({
    required this.id,
    required this.createdAt,
    required this.rating,
    required this.category,
    required this.message,
    this.orderId = '',
    this.source = 'local',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'rating': rating,
        'category': category,
        'message': message,
        'orderId': orderId,
        'source': source,
      };

  factory FeedbackEntry.fromJson(Map<String, dynamic> j) => FeedbackEntry(
        id: j['id'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        rating: (j['rating'] as num).toInt(),
        category: j['category'] as String,
        message: j['message'] as String,
        orderId: (j['orderId'] ?? '') as String,
        source: (j['source'] ?? 'local') as String,
      );
}
