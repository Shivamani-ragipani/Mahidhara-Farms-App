import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mahidhara_farms/controllers/app_controller.dart';
import 'package:mahidhara_farms/data/catalog.dart';
import 'package:mahidhara_farms/models/models.dart';
import 'package:mahidhara_farms/screens/cart_screen.dart';
import 'package:mahidhara_farms/screens/checkout_screen.dart';
import 'package:mahidhara_farms/screens/home_screen.dart';
import 'package:mahidhara_farms/config/app_config.dart';
import 'package:mahidhara_farms/services/services.dart';
import 'package:mahidhara_farms/services/supabase_service.dart';
import 'package:mahidhara_farms/theme/app_theme.dart';
import 'package:mahidhara_farms/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('catalogue', () {
    test('catalogue: 19 products incl. WhatsApp catalogue additions', () {
      expect(kCatalog.length, 19);
      expect(
        kCatalog.map((p) => p.id),
        [
          'groundnut_oil',
          'safflower_oil',
          'sesame_oil',
          'sunflower_oil',
          'oils_combo',
          'oils_combo_2',
          'pallilu',
          'karampodi',
          'turmeric_powder',
          'sambar_powder',
          'coriander_powder',
          'bath_powder',
          'pink_salt',
          'wheat_flour',
          'multigrain_flour',
          'ragi_powder',
          'sesame_seeds',
          'green_grams',
          'biyyam_rice',
        ],
      );
      expect(kCategories, [
        'All', 'Oils', 'Combos', 'Pallilu', 'Karampodi',
        'Powders', 'Flours', 'Grains', 'Rice'
      ]);
      // WhatsApp catalogue prices (30 Dec 2026)
      expect(productById('turmeric_powder')!.packs.first.price, 70);
      expect(productById('green_grams')!.packs.first.price, 160);
      expect(productById('sesame_seeds')!.packs.first.mrp, 195);
    });

    test('website prices and MRPs (mahidharafarms.com)', () {
      PackOption pack(String id, String label) =>
          productById(id)!.packs.firstWhere((p) => p.label == label);
      expect(pack('groundnut_oil', '1 L').price, 400);
      expect(pack('groundnut_oil', '1 L').mrp, 520);
      expect(pack('groundnut_oil', '5 L').price, 1950);
      expect(pack('groundnut_oil', '5 L').mrp, 2535);
      expect(pack('safflower_oil', '1 L').price, 530);
      expect(pack('safflower_oil', '5 L').mrp, 3350);
      expect(pack('sesame_oil', '1 L').price, 580);
      expect(pack('sunflower_oil', '1 L').price, 500);
      expect(pack('oils_combo', '3 × 1 L').price, 1430);
      expect(pack('oils_combo_2', '3 × 1 L').mrp, 2002);
      expect(pack('pallilu', '1 kg').price, 190);
      expect(pack('karampodi', '500 g').price, 225);
      expect(pack('biyyam_rice', '25 kg').price, 1599);
      expect(pack('groundnut_oil', '1 L').discountPercent, 23);
    });
  });

  group('money + pricing', () {
    test('Indian rupee grouping', () {
      expect(formatInr(90), '₹90');
      expect(formatInr(999), '₹999');
      expect(formatInr(1599), '₹1,599');
      expect(formatInr(175000), '₹1,75,000');
    });

    test('delivery fee threshold', () {
      expect(Pricing.deliveryFeeFor(0), 0);
      expect(Pricing.deliveryFeeFor(998), 0);
      expect(Pricing.deliveryFeeFor(999), 0);
      expect(Pricing.deliveryFeeFor(2500), 0);
      expect(Pricing.amountToFreeDelivery(700), 299);
      expect(Pricing.amountToFreeDelivery(999), 0);
    });

    test('minimum order (0 = no minimum by default)', () {
      expect(Pricing.meetsMinimum(60), isTrue);
      expect(Pricing.meetsMinimum(198, minimum: 199), isFalse);
      expect(Pricing.meetsMinimum(199, minimum: 199), isTrue);
    });
  });

  group('validators', () {
    test('Indian mobile numbers', () {
      expect(Validators.phone('9876543210'), isNull);
      expect(Validators.phone('+91 98765 43210'), isNull);
      expect(Validators.phone('09876543210'), isNull);
      expect(Validators.phone('1234567890'), isNotNull);
      expect(Validators.phone('98765'), isNotNull);
      expect(Validators.phone(''), isNotNull);
      expect(Validators.normalizePhone('+91 98765 43210'), '9876543210');
    });

    test('pincode', () {
      expect(Validators.pincode('500001'), isNull);
      expect(Validators.pincode('050001'), isNotNull);
      expect(Validators.pincode('50001'), isNotNull);
    });

    test('UTR', () {
      expect(Validators.utr('402812345678'), isNull);
      expect(Validators.utr('short'), isNotNull);
      expect(Validators.utr(''), isNotNull);
    });
  });

  group('order id, UPI, WhatsApp', () {
    test('order id format', () {
      expect(OrderIds.format(DateTime(2026, 12, 20), 42), 'MF-20261220-0042');
      expect(OrderIds.format(DateTime(2027, 1, 5), 7), 'MF-20270105-0007');
    });

    test('UPI URI carries amount and order id', () {
      final uri = UpiService.buildUri(
        vpa: 'mahidharafarms@okhdfc',
        payeeName: 'Mahidhara Farms',
        amountRupees: 909,
        orderId: 'MF-20261220-0042',
      );
      expect(uri, startsWith('upi://pay?'));
      expect(uri, contains('pa=mahidharafarms%40okhdfc'));
      expect(uri, contains('am=909.00'));
      expect(uri, contains('cu=INR'));
      expect(uri, contains('tn=MF-20261220-0042'));
    });

    Order sampleOrder(PaymentMethod method) => Order(
          id: 'MF-20261220-0042',
          createdAt: DateTime(2026, 12, 20, 13, 30),
          items: const [
            OrderItem(
                productId: 'groundnut_oil',
                name: 'Groundnut Oil',
                packLabel: '1 L',
                price: 360,
                qty: 2),
            OrderItem(
                productId: 'karampodi',
                name: 'Karampodi',
                packLabel: '250 g',
                price: 140,
                qty: 1),
          ],
          subtotal: 860,
          deliveryFee: 0,
          total: 860,
          paymentMethod: method,
          status: method == PaymentMethod.upi
              ? OrderStatus.paymentVerificationPending
              : OrderStatus.codConfirmationPending,
          utr: method == PaymentMethod.upi ? '402812345678' : null,
          customer: CustomerProfile(
            name: 'Test Customer',
            phone: '9876543210',
            address: '1-2-3, Main Road, Hyderabad',
            pincode: '500001',
            landmark: 'Near temple',
          ),
        );

    test('WhatsApp order message (UPI)', () {
      final msg =
          WhatsAppService.buildOrderMessage(sampleOrder(PaymentMethod.upi));
      expect(msg, contains('Namaste Mahidhara Farms'));
      expect(msg, contains('Order: MF-20261220-0042'));
      expect(msg, contains('Customer: Test Customer'));
      expect(msg, contains('Phone: 9876543210'));
      expect(msg, contains('Pincode: 500001'));
      expect(msg, contains('- Groundnut Oil (1 L) x 2 = ₹720'));
      expect(msg, contains('Subtotal: ₹860'));
      expect(msg, contains('Delivery: FREE'));
      expect(msg, contains('Total: ₹860'));
      expect(msg, contains('UTR: 402812345678'));
      expect(msg, contains('Please check and confirm'));
    });

    test('WhatsApp order message (COD)', () {
      final msg =
          WhatsAppService.buildOrderMessage(sampleOrder(PaymentMethod.cod));
      expect(msg, contains('Payment: Cash on Delivery'));
      expect(msg, isNot(contains('UTR')));
    });

    test('wa.me URI is encoded', () {
      final uri = WhatsAppService.waMeUri('91 98765 43210', 'Hello & welcome');
      expect(uri.toString(),
          'https://wa.me/919876543210?text=Hello%20%26%20welcome');
    });
  });

  group('controller cart + orders', () {
    late AppController controller;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      Get.reset();
      controller = AppController();
      Get.put(controller);
      await controller.load();
    });

    tearDown(() => Get.reset());

    test('cart totals and delivery fee', () {
      final oil = productById('groundnut_oil')!;
      controller.addToCart(oil, oil.packs[0], qty: 2); // 2 x 400
      expect(controller.cartCount, 2);
      expect(controller.subtotal, 800);
      expect(controller.deliveryFee, 0);
      expect(controller.total, 800);

      // Biyyam (Rice) is NOT Available: it cannot be added to cart.
      final rice = productById('biyyam_rice')!;
      expect(rice.available, isFalse);
      controller.addToCart(rice, rice.packs[0]);
      expect(controller.subtotal, 800);
      expect(controller.deliveryFee, 0);
      expect(controller.total, 800);
    });

    test('quantity edit and remove', () {
      final p = productById('pallilu')!;
      controller.addToCart(p, p.packs[0]);
      final item = controller.cart.single;
      controller.setQty(item, 3);
      expect(controller.subtotal, 570);
      controller.setQty(item, 0);
      expect(controller.cart, isEmpty);
    });

    test('quantity capped at 99 (database limit)', () {
      final p = productById('pallilu')!;
      controller.addToCart(p, p.packs[0], qty: 150);
      expect(controller.cart.single.qty, 99);
      controller.addToCart(p, p.packs[0], qty: 10);
      expect(controller.cart.single.qty, 99);
      controller.setQty(controller.cart.single, 500);
      expect(controller.cart.single.qty, 99);
    });

    test('search and category filter', () {
      controller.searchQuery.value = 'palli';
      expect(controller.visibleProducts.map((p) => p.id),
          containsAll(['groundnut_oil', 'pallilu']));
      controller.searchQuery.value = '';
      controller.category.value = 'Rice';
      expect(controller.visibleProducts.single.id, 'biyyam_rice');
    });

    test('COD order: honest status, cart cleared, saved', () async {
      final p = productById('karampodi')!;
      controller.useServerOrders = false;
      controller.addToCart(p, p.packs[0], qty: 1); // 225
      final order = await controller.placeOrder(
        customer: CustomerProfile(
          name: 'Test Customer',
          phone: '9876543210',
          address: '1-2-3, Main Road, Hyderabad',
          pincode: '500001',
        ),
        paymentMethod: PaymentMethod.cod,
      );
      expect(order.id, matches(RegExp(r'^MF-\d{8}-\d{4}$')));
      expect(order.status, OrderStatus.codConfirmationPending);
      expect(order.total, 225); // free delivery
      expect(controller.cart, isEmpty);
      expect(controller.orders.single.id, order.id);
      // Persisted: a fresh store read returns it.
      final reloaded = await controller.store.loadOrders();
      expect(reloaded.single.id, order.id);
    });

    test('UPI order is never auto-marked paid', () async {
      controller.useServerOrders = false;
      final p = productById('sesame_oil')!;
      controller.addToCart(p, p.packs[0]);
      final reserved = await controller.reserveOrderId();
      final order = await controller.placeOrder(
        customer: CustomerProfile(
          name: 'Test Customer',
          phone: '9876543210',
          address: '1-2-3, Main Road, Hyderabad',
          pincode: '500001',
        ),
        paymentMethod: PaymentMethod.upi,
        utr: '402812345678',
        presetId: reserved,
      );
      expect(order.id, reserved);
      expect(order.status, OrderStatus.paymentVerificationPending);
      expect(order.status.toLowerCase(), isNot(contains('paid')));
    });
  });

  group('supabase payloads + fallback', () {
    test('paise conversion', () {
      expect(rupeesToPaise(360), 36000);
      expect(paiseToRupees(36000), 360);
      expect(paiseToRupees(159900), 1599);
      expect(paiseToRupees(4900), 49);
    });

    test('supabase configured with live project URL + publishable key', () {
      expect(AppConfig.supabaseConfigured, isTrue);
      expect(SupabaseService.instance.configured, isTrue);
      expect(AppConfig.supabaseUrl, contains('.supabase.co'));
      expect(AppConfig.supabaseAnonKey, startsWith('sb_publishable_'));
    });

    test('place_order payload sends items, never money', () {
      final payload = buildPlaceOrderPayload(
        customer: CustomerProfile(
          name: 'Test Customer',
          phone: '+91 98765 43210',
          address: '1-2-3, Main Road, Hyderabad',
          pincode: '500001',
          landmark: 'Near temple',
        ),
        paymentMethod: PaymentMethod.upi,
        items: [
          CartItem(
              productId: 'groundnut_oil', packLabel: '1 L', price: 360, qty: 2),
        ],
        utr: '402812345678',
        clientOrderCode: 'MF-20261220-0042',
      );
      expect(payload['p_customer_phone'], '9876543210');
      expect(payload['p_payment_method'], 'upi');
      expect(payload['p_utr'], '402812345678');
      expect(payload['p_client_order_code'], 'MF-20261220-0042');
      final items = payload['p_items'] as List;
      expect(items.single, {
        'product_slug': 'groundnut_oil',
        'pack_label': '1 L',
        'quantity': 2,
      });
      // Server computes totals: no price/total keys anywhere.
      expect(payload.keys.any((k) => k.contains('total')), isFalse);
      expect(payload.keys.any((k) => k.contains('price')), isFalse);
    });

    test('COD payload has no UTR', () {
      final payload = buildPlaceOrderPayload(
        customer: CustomerProfile(
            name: 'A B',
            phone: '9876543210',
            address: '1-2-3, Main Road',
            pincode: '500001'),
        paymentMethod: PaymentMethod.cod,
        items: [
          CartItem(productId: 'pallilu', packLabel: '1 kg', price: 170, qty: 1)
        ],
        utr: 'should-be-dropped',
      );
      expect(payload['p_utr'], isNull);
    });

    test('feedback category codes', () {
      expect(feedbackCategoryCode('Product quality'), 'product_quality');
      expect(feedbackCategoryCode('Report an issue'), 'report_issue');
      expect(feedbackCategoryCode('Something else'), 'other');
    });

    test('parseCatalogue maps rows, paise and bundled image fallback', () {
      final products = parseCatalogue(
        categoryRows: [
          {'id': 'c1', 'name': 'Oils'},
        ],
        productRows: [
          {
            'id': 'p1',
            'category_id': 'c1',
            'slug': 'groundnut_oil',
            'name': 'Groundnut Oil',
            'local_name': 'Palli Nune',
            'description': '',
            'image_asset': null,
            'usage_info': null,
            'storage_info': null,
            'sort_order': 1,
          },
          {
            'id': 'p2',
            'category_id': 'c1',
            'slug': 'no_packs_product',
            'name': 'Hidden',
            'sort_order': 2,
          },
        ],
        variantRows: [
          {
            'id': 'v2',
            'product_id': 'p1',
            'pack_label': '1 L',
            'price_paise': 37500,
            'mrp_paise': 52000,
            'sort_order': 2,
          },
          {
            'id': 'v1',
            'product_id': 'p1',
            'pack_label': '500 ml',
            'price_paise': 19000,
            'sort_order': 1,
          },
        ],
      );
      expect(products.length, 1); // product without packs is hidden
      expect(products.single.category, 'Oils');
      expect(products.single.image, 'assets/images/groundnut_oil.jpg');
      expect(products.single.packs.map((p) => p.label), ['500 ml', '1 L']);
      expect(products.single.packs[1].price, 375); // live price wins
      expect(products.single.packs[1].mrp, 520); // live MRP carried through
      expect(products.single.packs[1].variantId, 'v2');
    });

    test('RemoteSettings parses paise settings rows', () {
      final settings = RemoteSettings.fromRows([
        {'key': 'delivery_fee_paise', 'value': 4900},
        {'key': 'free_delivery_threshold_paise', 'value': 99900},
        {'key': 'min_order_paise', 'value': 0},
        {'key': 'whatsapp_number', 'value': '919876543210'},
        {'key': 'upi_id', 'value': 'mahidharafarms@okhdfc'},
      ]);
      expect(settings.deliveryFeeRupees, 49);
      expect(settings.freeDeliveryAboveRupees, 999);
      expect(settings.minimumOrderRupees, 0);
      expect(settings.whatsappNumber, '919876543210');
      expect(settings.upiId, 'mahidharafarms@okhdfc');
    });

    test('status labels are honest', () {
      expect(paymentStatusLabel('pending_verification'),
          'Payment Verification Pending');
      expect(paymentStatusLabel('verified'), 'Payment Verified');
      expect(orderStatusLabel('out_for_delivery'), 'Packing'); // step removed
    });
  });

  testWidgets('home shows products and search', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Get.reset();
    final controller = AppController();
    Get.put(controller);
    await controller.load();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(body: HomeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(BrandMark), findsWidgets);
    expect(find.text('Mahidhara Farms'), findsOneWidget);
    expect(find.text('Groundnut Oil 1 L'), findsWidgets);
    expect(find.text('Groundnut Oil 5 L'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('ADD'), findsWidgets);
    Get.reset();
  });

  group('polish: large text (textScale 1.3) has no overflow', () {
    Future<AppController> seeded(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      Get.reset();
      final controller = AppController();
      Get.put(controller);
      await controller.load();
      controller.addToCart(kCatalog[0], kCatalog[0].packs[1], qty: 2);
      controller.addToCart(kCatalog[6], kCatalog[6].packs[0]);
      controller.profile.value = CustomerProfile(
        name: 'Priya Sharma',
        phone: '9876543210',
        address: '12, MG Road, Hyderabad',
        pincode: '500001',
        landmark: 'Near temple',
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return controller;
    }

    Widget app(Widget home) => GetMaterialApp(
          theme: buildAppTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
                textScaler: TextScaler.linear(1.3), size: Size(390, 844)),
            child: home,
          ),
        );

    testWidgets('home at textScale 1.3', (tester) async {
      await seeded(tester);
      await tester.pumpWidget(app(const Scaffold(body: HomeScreen())));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      expect(find.text('Groundnut Oil 1 L'), findsWidgets);
      Get.reset();
    });

    testWidgets('cart at textScale 1.3', (tester) async {
      await seeded(tester);
      await tester.pumpWidget(app(const Scaffold(body: CartScreen())));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Proceed to Checkout'), findsOneWidget);
      Get.reset();
    });

    testWidgets('checkout at textScale 1.3', (tester) async {
      await seeded(tester);
      await tester.pumpWidget(app(const CheckoutScreen()));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      expect(find.text('Delivery details'), findsOneWidget);
      Get.reset();
    });
  });

  group('order success navigation', () {
    testWidgets('View my orders closes the success screen and selects Orders',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      Get.reset();
      final controller = AppController();
      Get.put(controller);
      await controller.load();
      controller.useServerOrders = false;
      final product = productById('karampodi')!;
      controller.addToCart(product, product.packs[0]);
      final order = await controller.placeOrder(
        customer: CustomerProfile(
          name: 'Test Customer',
          phone: '9876543210',
          address: '1-2-3, Main Road, Hyderabad',
          pincode: '500001',
        ),
        paymentMethod: PaymentMethod.cod,
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => OrderSuccessScreen(order: order)),
                  ),
                  child: const Text('open success'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open success'));
      await tester.pumpAndSettle();

      final viewOrders = find.text('View my orders');
      await tester.scrollUntilVisible(viewOrders, 240,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(viewOrders);
      await tester.pumpAndSettle();

      expect(find.byType(OrderSuccessScreen), findsNothing);
      expect(controller.tabIndex.value, 3);
      Get.reset();
    });
  });

  group('production hardening', () {
    test('UTR normalised to uppercase in payload', () {
      final payload = buildPlaceOrderPayload(
        customer: CustomerProfile(
            name: 'Test User',
            phone: '9876543210',
            address: '123 Test Street, Hyderabad',
            pincode: '500001'),
        paymentMethod: PaymentMethod.upi,
        items: const [],
        utr: ' ab12cd34 ',
        clientOrderCode: 'MF-20261230-0001',
      );
      expect(payload['p_utr'], 'AB12CD34');
      expect(payload['p_client_order_code'], 'MF-20261230-0001');
    });
    test('UPI amount reconciliation', () {
      expect(
          upiAmountReconciles(localTotalRupees: 449, serverTotalPaise: 44900),
          isTrue);
      expect(
          upiAmountReconciles(localTotalRupees: 449, serverTotalPaise: 40000),
          isFalse);
    });
    test('place order result types are distinct', () {
      expect(const PlaceOrderRejected('no'), isA<PlaceOrderResult>());
      expect(const PlaceOrderUnavailable(), isNot(isA<PlaceOrderRejected>()));
    });
  });

  group('claude review fixes', () {
    test('request id is uuid v4 and stable until success', () {
      final c = AppController();
      final id = c.pendingRequestId;
      expect(
          id,
          matches(RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
      expect(c.pendingRequestId, id);
    });
    test('friendly error mapping hides raw codes', () {
      expect(friendlyOrderError('RATE_LIMITED'), contains('Too many orders'));
      expect(friendlyOrderError('SOME_INTERNAL_CODE'),
          isNot(contains('SOME_INTERNAL')));
    });
  });

  group('v2.5 withdraw, support, plain words', () {
    test('old COD status never shows COD to customers', () {
      final o = Order(
        id: 'MF-1',
        createdAt: DateTime(2026, 12, 30),
        items: const [],
        subtotal: 225,
        deliveryFee: 0,
        total: 225,
        paymentMethod: PaymentMethod.cod,
        status: 'Order Placed — COD, confirmation pending',
        customer: CustomerProfile(name: 'Test', phone: '9876543210'),
      );
      expect(o.displayStatus, contains('Cash on Delivery'));
      expect(o.displayStatus, isNot(contains('COD')));
      // Delivered on server must override stale local pending text.
      final delivered = o.copyWith(
          serverOrderStatus: 'delivered', serverPaymentStatus: 'collected');
      expect(delivered.displayStatus, 'Delivered · Cash Collected');
    });

    test('support contacts come from database settings, deduped', () {
      AppConfig.remoteSupport1Name = 'Support One';
      AppConfig.remoteSupport1Number = '919876543210';
      AppConfig.remoteSupport2Name = 'Support Two';
      AppConfig.remoteSupport2Number = '919876543211';
      final contacts = AppConfig.supportContacts;
      expect(contacts.length, 2);
      expect(contacts.first.label, 'Support One');
      expect(contacts.first.display, '+91 98765 43210');
      AppConfig.remoteSupport1Name = null;
      AppConfig.remoteSupport1Number = null;
      AppConfig.remoteSupport2Name = null;
      AppConfig.remoteSupport2Number = null;
    });

    test('withdraw allowed only before packing', () async {
      SharedPreferences.setMockInitialValues({});
      final c = AppController();
      Order mk(String? server) => Order(
            id: 'MF-2',
            createdAt: DateTime(2026, 12, 30),
            items: const [],
            subtotal: 100,
            deliveryFee: 0,
            total: 100,
            paymentMethod: PaymentMethod.cod,
            status: 'Order placed — confirmation pending',
            customer: CustomerProfile(name: 'Test', phone: '9876543210'),
            serverOrderStatus: server,
          );
      expect(c.canWithdraw(mk('placed')), isTrue);
      expect(c.canWithdraw(mk('confirmed')), isTrue);
      expect(c.canWithdraw(mk('packing')), isFalse);
      expect(c.canWithdraw(mk('delivered')), isFalse);
      expect(c.canWithdraw(mk('cancelled')), isFalse);
      final local = mk(null);
      c.orders.assignAll([local]);
      expect(await c.withdrawOrder(local), isNull);
      expect(c.orders.first.status, 'Withdrawn');
      expect(c.orders.first.serverOrderStatus, 'cancelled');
    });
  });
}
