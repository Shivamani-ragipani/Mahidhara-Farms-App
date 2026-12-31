import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mahidhara_farms/controllers/app_controller.dart';
import 'package:mahidhara_farms/data/catalog.dart';
import 'package:mahidhara_farms/main_ops.dart';
import 'package:mahidhara_farms/models/models.dart';
import 'package:mahidhara_farms/screens/checkout_screen.dart';
import 'package:mahidhara_farms/screens/home_screen.dart';
import 'package:mahidhara_farms/screens/orders_profile.dart';
import 'package:mahidhara_farms/screens/product_detail_screen.dart';
import 'package:mahidhara_farms/screens/shell_screen.dart';
import 'package:mahidhara_farms/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders real app screens at phone resolution and writes PNGs into
/// `../../docs/screenshots/` when run with `flutter test --update-goldens`.
const _outDir = '../../docs/screenshots';

const _brandImages = [
  'assets/images/logo_official.png',
  'assets/images/logo_mark.png',
  'assets/images/logo_wordmark.png',
];

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(rootBundle.load('assets/fonts/$f'));
    }
    await loader.load();
  }

  await family('Manrope', [
    'Manrope-400.ttf',
    'Manrope-500.ttf',
    'Manrope-600.ttf',
    'Manrope-700.ttf',
    'Manrope-800.ttf',
  ]);
  await family('BricolageGrotesque', [
    'BricolageGrotesque-600.ttf',
    'BricolageGrotesque-700.ttf',
    'BricolageGrotesque-800.ttf',
  ]);
  await family('NotoSansTelugu', [
    'NotoSansTelugu-400.ttf',
    'NotoSansTelugu-600.ttf',
  ]);
  await family('NotoSansDevanagari', [
    'NotoSansDevanagari-400.ttf',
    'NotoSansDevanagari-600.ttf',
  ]);

  // Material icons live in the Flutter SDK cache, not in the app bundle.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final candidates = [
    if (flutterRoot.isNotEmpty)
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '/opt/flutter3504/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
    break;
  }
}

/// Assets only decode outside the fake-async zone, so the harness waits for
/// every photo to be ready before taking the picture.
Future<void> _precacheImages(WidgetTester tester) async {
  final context = tester.element(find.byType(GetMaterialApp));
  final assets = <String>{
    ...kCatalog.map((p) => p.image),
    ...kHomeHeroSlides.map((s) => s.image),
    ..._brandImages,
  };
  await tester.runAsync(() async {
    for (final asset in assets) {
      await precacheImage(AssetImage(asset), context, onError: (_, __) {});
    }
  });
  await tester.pump();
}

Future<AppController> _seed({bool withCart = true}) async {
  SharedPreferences.setMockInitialValues({});
  Get.reset();
  final controller = AppController();
  Get.put(controller);
  await controller.load();
  controller.useServerOrders = false;
  controller.profile.value = CustomerProfile(
    name: 'Priya Sharma',
    phone: '9876543210',
    address: '12-4-56, MG Road, Secunderabad, Hyderabad',
    pincode: '500003',
    landmark: 'Near Ganesh temple',
  );
  if (withCart) {
    final oil = productById('groundnut_oil')!;
    controller.addToCart(oil, oil.packs.first, qty: 1);
    final turmeric = productById('turmeric_powder')!;
    controller.addToCart(turmeric, turmeric.packs.first, qty: 2);
    final pallilu = productById('pallilu')!;
    controller.addToCart(pallilu, pallilu.packs.first);
  }
  return controller;
}

Future<void> _shoot(
  WidgetTester tester,
  Widget home,
  String name, {
  Duration settle = const Duration(milliseconds: 1100),
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(430 * 2, 932 * 2);
  addTearDown(tester.view.reset);
  // Keep real elevation shadows in the captured PNGs.
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);

  await tester.pumpWidget(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: home,
    ),
  );
  await tester.pump(const Duration(milliseconds: 80));
  await _precacheImages(tester);
  // Let resized (cacheWidth) decodes settle before the frame is frozen.
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  });
  await tester.pump(settle);
  await tester.pump(const Duration(milliseconds: 120));
  await expectLater(
    find.byType(GetMaterialApp),
    matchesGoldenFile('$_outDir/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_loadFonts);

  testWidgets('01 home', (tester) async {
    await _seed();
    await _shoot(tester, const ShellScreen(), '01-home');
    Get.reset();
  });

  testWidgets('02 shop', (tester) async {
    final controller = await _seed();
    controller.tabIndex.value = 1;
    await _shoot(tester, const ShellScreen(), '02-shop');
    Get.reset();
  });

  testWidgets('03 product detail', (tester) async {
    await _seed();
    await _shoot(
      tester,
      ProductDetailScreen(product: productById('groundnut_oil')!),
      '03-product-detail',
    );
    Get.reset();
  });

  testWidgets('04 cart', (tester) async {
    final controller = await _seed();
    controller.tabIndex.value = 2;
    await _shoot(tester, const ShellScreen(), '04-cart');
    Get.reset();
  });

  testWidgets('05 checkout', (tester) async {
    await _seed();
    await _shoot(tester, const CheckoutScreen(), '05-checkout');
    Get.reset();
  });

  testWidgets('06 order success', (tester) async {
    final controller = await _seed();
    final order = await controller.placeOrder(
      customer: controller.profile.value,
      paymentMethod: PaymentMethod.cod,
    );
    await _shoot(
      tester,
      OrderSuccessScreen(order: order),
      '06-order-success',
      settle: const Duration(milliseconds: 1400),
    );
    Get.reset();
  });

  testWidgets('07 orders', (tester) async {
    final controller = await _seed();
    await controller.placeOrder(
      customer: controller.profile.value,
      paymentMethod: PaymentMethod.cod,
    );
    controller.tabIndex.value = 3;
    await _shoot(tester, const ShellScreen(), '07-orders');
    Get.reset();
  });

  testWidgets('08 support', (tester) async {
    final controller = await _seed();
    controller.tabIndex.value = 4;
    await _shoot(tester, const ShellScreen(), '08-support');
    Get.reset();
  });

  testWidgets('10 ops login', (tester) async {
    final email = TextEditingController();
    final password = TextEditingController();
    addTearDown(email.dispose);
    addTearDown(password.dispose);
    await _shoot(
      tester,
      OpsSignInScreen(
        email: email,
        password: password,
        busy: false,
        showPassword: false,
        error: null,
        onTogglePassword: () {},
        onSubmit: () {},
      ),
      '10-ops-login',
    );
  });

  testWidgets('09 profile', (tester) async {
    final controller = await _seed();
    controller.tabIndex.value = 5;
    await _shoot(tester, const Scaffold(body: ProfileScreen()), '09-profile');
    Get.reset();
  });
}
