import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../models/models.dart';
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
    await controller.load();
    final seen = await controller.store.onboardingSeen();
    await Future<void>.delayed(Duration(milliseconds: reduce ? 120 : 900));
    if (!mounted) return;
    final needsProfile = !controller.profile.value.isComplete;
    Navigator.of(context).pushReplacement(
      appRoute(!seen
          ? const OnboardingScreen()
          : needsProfile
              ? const CreateProfileScreen()
              : const ShellScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reducedMotion(context);
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.paper, AppColors.iceDeep],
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
                    color: AppColors.textSecondary,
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
                  style: AppText.caption
                      .copyWith(color: AppColors.textSecondary, fontSize: 12)),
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
      'Place the order in the app, and pay by UPI or cash when it arrives.',
      'assets/images/karampodi.jpg',
    ),
  ];

  Future<void> _finish() async {
    final c = Get.find<AppController>();
    await c.store.setOnboardingSeen();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(appRoute(c.profile.value.isComplete
        ? const ShellScreen()
        : const CreateProfileScreen()));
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
                    child: Text(Get.find<AppController>().tr('skip')),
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.xl),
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
                                  cacheWidth:
                                      (440 * dpr).clamp(240, 1000).round(),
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
                      child: Text(Get.find<AppController>().tr('back')),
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
                        child: Text(_page == _pages.length - 1
                            ? 'Start ordering'
                            : 'Next'),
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

/// First page when profile is not created yet. Not mandatory: Skip goes
/// straight to shopping; details are asked again at checkout and then
/// saved/autofilled (existing profile flow).
class CreateProfileScreen extends StatefulWidget {
  const CreateProfileScreen({super.key});
  @override
  State<CreateProfileScreen> createState() => _CreateProfileScreenState();
}

class _CreateProfileScreenState extends State<CreateProfileScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _pincode = TextEditingController();
  final _landmark = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final p = Get.find<AppController>().profile.value;
    _name.text = p.name;
    _phone.text = p.phone;
    _address.text = p.address;
    _pincode.text = p.pincode;
    _landmark.text = p.landmark;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _pincode, _landmark]) {
      c.dispose();
    }
    super.dispose();
  }

  void _goHome() =>
      Navigator.of(context).pushReplacement(appRoute(const ShellScreen()));

  Future<void> _save() async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (_name.text.trim().isEmpty ||
        digits.length < 10 ||
        _address.text.trim().isEmpty ||
        _pincode.text.trim().length != 6) {
      setState(() => _error =
          'Please fill name, 10-digit mobile, address and 6-digit pincode — or tap Skip for now.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Get.find<AppController>().saveProfile(CustomerProfile(
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      pincode: _pincode.text.trim(),
      landmark: _landmark.text.trim(),
    ));
    if (mounted) _goHome();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label,
            {TextInputType? kb, int? max}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            keyboardType: kb,
            maxLength: max,
            decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                counterText: ''),
          ),
        );
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: _busy ? null : _goHome,
                  child: Text(Get.find<AppController>().tr('skip_for_now'))),
            ),
            Center(
                child: Image.asset('assets/images/logo_official.png',
                    height: 110)),
            const SizedBox(height: 16),
            Text(Get.find<AppController>().tr('create_profile'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium),
            const Text(
                'Save your details once. Next time, checkout fills them automatically.',
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
            field(_name, 'Full name'),
            field(_phone, 'Mobile number', kb: TextInputType.phone, max: 16),
            field(_address, 'Full address'),
            field(_landmark, 'Landmark (optional)'),
            field(_pincode, 'Pincode', kb: TextInputType.number, max: 6),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!,
                    style: const TextStyle(color: AppColors.error)),
              ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save and continue'),
            ),
          ],
        ),
      ),
    );
  }
}
