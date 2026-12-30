import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'shell_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    if (!mounted) return;
    // Warm only the hero still-life so the home hero has no first-paint pop.
    precacheImage(
      const AssetImage('assets/images/groundnut_oil.jpg'),
      context,
      onError: (_, __) {},
    );
    final controller = Get.find<AppController>();
    final reduce = reducedMotion(context);
    final seen = await controller.store.onboardingSeen();
    await Future<void>.delayed(Duration(milliseconds: reduce ? 120 : 900));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      appRoute(seen ? const ShellScreen() : const OnboardingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reducedMotion(context);
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.ink, AppColors.inkBlue],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: reduce ? 1 : 0.88, end: 1),
                duration: motionOf(context, AppMotion.slow),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: const BrandMark(size: 116, light: true),
              ),
              const SizedBox(height: AppSpace.lg),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: reduce ? 1 : 0, end: 1),
                duration: motionOf(context, AppMotion.slow),
                curve: AppMotion.enter,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                      offset: Offset(0, 10 * (1 - t)), child: child),
                ),
                child: const LeafLogo(height: 30, light: true),
              ),
              const SizedBox(height: AppSpace.md),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpace.xxxl),
                child: Text(
                  'Cold-pressed oils and farm staples,\nfrom our farmer company in Hyderabad.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontFamilyFallback: ['NotoSansTelugu'],
                    color: AppColors.onDarkMuted,
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Spacer(flex: 4),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.sky,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              Text('mahidharafarms.com',
                  style: AppText.caption.copyWith(
                      color: AppColors.onDarkMuted, fontSize: 12)),
              const SizedBox(height: AppSpace.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  static const _pages = [
    (
      'SEED TO PLATE',
      'From our fields\nto your kitchen.',
      'Mahidhara Farmers Producer Company is a farmer-owned company in Hyderabad, selling its own cold-pressed oils and farm products directly to you.',
      'assets/images/groundnut_oil.jpg',
    ),
    (
      'PICK YOUR PACKS',
      'Four oils. Two combos.\nThe pantry.',
      'Choose 1 L or 5 L packs, add to cart and see the full bill before you order.',
      'assets/images/oils_combo.jpg',
    ),
    (
      'PAY YOUR WAY',
      'UPI or cash\non delivery.',
      'Place the order, send it to us on WhatsApp, and pay by UPI or cash when it arrives.',
      'assets/images/karampodi.jpg',
    ),
  ];

  Future<void> _finish() async {
    await Get.find<AppController>().store.setOnboardingSeen();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(appRoute(const ShellScreen()));
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.page, AppSpace.sm, AppSpace.md, 0),
              child: Row(
                children: [
                  const LeafLogo(height: 22),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _finish();
                    },
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final p = _pages[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                    child: Column(
                      children: [
                        const SizedBox(height: AppSpace.md),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.ice,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.xl),
                                  border: Border.all(color: AppColors.hairline),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.asset(
                                  p.$4,
                                  width: double.infinity,
                                  height: double.infinity,
                                  fit: BoxFit.cover,
                                  cacheWidth: (440 * dpr).clamp(240, 1000).round(),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.xl),
                        Text(p.$1,
                            style: AppText.overline
                                .copyWith(color: AppColors.blueDark)),
                        const SizedBox(height: AppSpace.sm),
                        Text(p.$2,
                            textAlign: TextAlign.center,
                            style: AppText.display
                                .copyWith(fontSize: 26, height: 1.08)),
                        const SizedBox(height: AppSpace.md),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: Text(p.$3,
                              textAlign: TextAlign.center,
                              style: AppText.bodyMuted),
                        ),
                        const SizedBox(height: AppSpace.lg),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    Semantics(
                      label: 'Slide ${i + 1} of ${_pages.length}',
                      selected: _page == i,
                      child: AnimatedContainer(
                        duration: motionOf(context, AppMotion.standard),
                        curve: AppMotion.curve,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: _page == i ? 26 : 8,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _page == i
                              ? AppColors.blue
                              : AppColors.hairlineStrong,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.xl),
              child: Row(
                children: [
                  if (_page > 0)
                    TextButton(
                      onPressed: () => _pageController.previousPage(
                        duration: motionOf(context, AppMotion.slow),
                        curve: AppMotion.enter,
                      ),
                      child: const Text('Back'),
                    ),
                  if (_page > 0) const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: PressScale(
                      child: FilledButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          if (_page == _pages.length - 1) {
                            _finish();
                          } else {
                            _pageController.nextPage(
                              duration: motionOf(context, AppMotion.slow),
                              curve: AppMotion.enter,
                            );
                          }
                        },
                        child: Text(
                            _page == _pages.length - 1 ? 'Start ordering' : 'Next'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
