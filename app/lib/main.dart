import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'config/app_config.dart';
import 'controllers/app_controller.dart';
import 'screens/shell_screen.dart';
import 'screens/splash_onboarding.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // No-op when Supabase placeholders are empty; never blocks startup.
  await SupabaseService.instance.init();
  Get.put(AppController(), permanent: true);
  runApp(const MahidharaFarmsApp());
}

class MahidharaFarmsApp extends StatelessWidget {
  const MahidharaFarmsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppConfig.companyName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.light,
      defaultTransition: Transition.fadeIn,
      transitionDuration: AppMotion.standard,
      home: const SplashScreen(),
      getPages: [
        GetPage(name: '/shell', page: () => const ShellScreen()),
      ],
    );
  }
}
