import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mahidhara_farms/controllers/app_controller.dart';
import 'package:mahidhara_farms/screens/home_screen.dart';
import 'package:mahidhara_farms/theme/app_theme.dart';
import 'package:mahidhara_farms/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppController> _controller() async {
  SharedPreferences.setMockInitialValues({});
  Get.reset();
  final controller = AppController();
  Get.put(controller);
  await controller.load();
  return controller;
}

Widget _phone(Widget child, {bool reducedMotion = false}) => GetMaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: reducedMotion,
        ),
        child: Scaffold(body: child),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('home hero has six slides including the company banner', () {
    expect(kHomeHeroSlides.length, 6);
    expect(kHomeHeroSlides.first.fullBleed, isTrue);
    expect(kHomeHeroSlides.where((s) => s.productId != null).length, 5);
  });

  testWidgets('hero showcase: shows slides, autoplays and reports taps',
      (tester) async {
    final controller = await _controller();
    final tapped = <HeroSlide>[];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_phone(HeroShowcase(
      controller: controller,
      slides: kHomeHeroSlides,
      onSlideTap: tapped.add,
    )));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Pure. Natural.\nFarm fresh.'), findsOneWidget);
    expect(find.text('Shop all'), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 1 of 6'), findsOneWidget);
    expect(find.bySemanticsLabel('Slide 6 of 6'), findsOneWidget);

    // Auto-slide advances one frame after the interval.
    await tester.pump(const Duration(milliseconds: 4600));
    await tester.pump(const Duration(milliseconds: 800));
    final pageView = tester.widget<PageView>(find.byType(PageView));
    expect(pageView.controller!.page, closeTo(1, 0.05));

    // Tapping the second frame opens it.
    await tester.tap(find.text('Groundnut Oil'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tapped.single.productId, 'groundnut_oil');

    // Tapping a dot jumps straight to that slide.
    await tester.tap(find.bySemanticsLabel('Slide 1 of 6'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 500));
    expect(pageView.controller!.page, closeTo(0, 0.05));

    await tester.pumpWidget(const SizedBox());
    Get.reset();
  });

  testWidgets('hero showcase respects reduced motion (no autoplay)',
      (tester) async {
    final controller = await _controller();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_phone(
      HeroShowcase(
        controller: controller,
        slides: kHomeHeroSlides,
        onSlideTap: (_) {},
      ),
      reducedMotion: true,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 6000));
    final pageView = tester.widget<PageView>(find.byType(PageView));
    expect(pageView.controller!.page, closeTo(0, 0.001));

    await tester.pumpWidget(const SizedBox());
    Get.reset();
  });

  testWidgets('delivery promise bar is proud and adapts to large text',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: const Scaffold(body: Center(child: DeliveryPromiseBar())),
    ));
    expect(find.text('FREE delivery on every order'), findsOneWidget);
    expect(find.text('UPI or Cash on Delivery'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: const MediaQuery(
        data: MediaQueryData(
            size: Size(390, 844), textScaler: TextScaler.linear(1.3)),
        child: Scaffold(
          body: SizedBox(width: 340, child: DeliveryPromiseBar()),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('UPI or Cash on Delivery'), findsNothing);
    expect(find.text('FREE delivery on every order'), findsOneWidget);
  });

  testWidgets('tilt 3D follows the pointer and settles back to flat',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: const Center(
        child: Tilt3D(
          child: SizedBox(width: 220, height: 220, child: ColoredBox(color: AppColors.blue)),
        ),
      ),
    ));
    Matrix4 matrix() => tester
        .widget<Transform>(find
            .descendant(of: find.byType(Tilt3D), matching: find.byType(Transform))
            .first)
        .transform;
    double tiltOf(Matrix4 m) => m.storage[2].abs() + m.storage[6].abs();

    expect(tiltOf(matrix()), 0);

    final box = tester.getRect(find.byType(Tilt3D));
    final gesture = await tester.startGesture(box.center);
    await gesture.moveTo(box.topRight - const Offset(6, 6));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 220));
    expect(tiltOf(matrix()), greaterThan(0.01));

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tiltOf(matrix()), closeTo(0, 0.0001));
  });

  testWidgets('tilt 3D stays flat when motion is reduced', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: const MediaQueryData(
            size: Size(390, 844), disableAnimations: true),
        child: const Center(
          child: Tilt3D(
            child: SizedBox(width: 220, height: 220, child: ColoredBox(color: AppColors.blue)),
          ),
        ),
      ),
    ));
    final box = tester.getRect(find.byType(Tilt3D));
    final gesture = await tester.startGesture(box.center);
    await gesture.moveTo(box.topRight - const Offset(6, 6));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 220));
    final transform = tester.widget<Transform>(find
        .descendant(of: find.byType(Tilt3D), matching: find.byType(Transform))
        .first);
    expect(transform.transform.storage[2].abs() + transform.transform.storage[6].abs(), 0);
    await gesture.up();
  });

  testWidgets('home leads with the hero showcase and promise bar',
      (tester) async {
    await _controller();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(GetMaterialApp(
      theme: buildAppTheme(),
      home: const Scaffold(body: HomeScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(HeroShowcase), findsOneWidget);
    expect(find.byType(DeliveryPromiseBar), findsOneWidget);
    expect(find.text('Empowering Farmers'), findsWidgets);
    expect(find.text('Mahidhara Farms'), findsOneWidget);
    // Only the profile icon sits in the home top bar.
    expect(find.byTooltip('Profile'), findsOneWidget);
    expect(find.byIcon(Icons.call), findsNothing);
    expect(find.byIcon(Icons.chat_bubble), findsNothing);

    await tester.pumpWidget(const SizedBox());
    Get.reset();
  });
}
