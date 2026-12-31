import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mahidhara Farms v3 design tokens — "Harvest depth" (official logo/website green).
///
/// One palette: leaf green, deep forest green, ink, white/ice. Brand tokens
/// keep their historic names (`blue`, `sky`, `blueDeep`) so every existing
/// widget is retuned from this file alone. See DESIGN-SYSTEM.md.
class AppColors {
  AppColors._();

  // Brand greens (historic "blue" names kept for compatibility)
  static const sky = Color(0xFF4CAF50); // leaf accents, illustration, highlights
  static const skySoft = Color(0xFFC8E6C9);
  static const skyOnDark = Color(0xFF81C784); // sky tuned for text on ink
  static const blue = Color(0xFF1B7A2E); // primary actions (white text 5.9:1)
  static const blueDark = Color(0xFF14532D); // pressed, deep headings
  static const blueDeep = Color(0xFF0B3D1E); // deepest blue accent

  // Ink
  static const ink = Color(0xFF0B2E13); // primary text, dark sections
  static const inkRaised = Color(0xFF123B1A); // dark cards on ink
  static const inkBlue = Color(0xFF1B5E20); // same-hue hero tone shift
  static const inkSoft = Color(0xFF2E4A33); // icons/lines on dark

  // Surfaces
  static const paper = Color(0xFFFFFFFF);
  static const ice = Color(0xFFFFFFFF); // app canvas
  static const iceDeep = Color(0xFFE8F5E9); // tinted panels, chips
  static const iceMute = Color(0xFFF4FBF4);

  // Text
  static const textPrimary = ink;
  static const textSecondary = Color(0xFF3E5A44); // 7.1:1 on white / 6.6 on ice
  static const textTertiary = Color(0xFF5F7A66); // 5.0:1 on white
  static const onDark = Color(0xFFFFFFFF);
  static const onDarkMuted = Color(0xFFC8E6C9); // 10.9:1 on ink
  static const onBlueMuted = Color(0xFFDFF2E2); // 5.2:1 on #0369A1

  // Lines
  static const hairline = Color(0x1407111F); // ink @ 8%
  static const hairlineStrong = Color(0x2407111F); // ink @ 14%
  static const hairlineOnDark = Color(0x24FFFFFF); // white @ 14%

  // Semantic
  static const success = Color(0xFF0E7C5A);
  static const successSurface = Color(0xFFE6F6EF);
  static const warning = Color(0xFF8A5300); // 6.3:1 on warningSurface
  static const warningSurface = Color(0xFFFFF4DB);
  static const warningBorder = Color(0xFFF1D49B);
  static const error = Color(0xFFB42318);
  static const errorSurface = Color(0xFFFDECEA);
  static const info = Color(0xFF14532D);
  static const infoSurface = Color(0xFFE8F5E9);

  // Third-party action
  static const whatsapp = Color(0xFF0B7A43); // white text 5.6:1
  static const whatsappPressed = Color(0xFF075F34);

  static const scrim = Color(0x9907111F);
}

/// 4pt-based spacing scale. Use these, not ad-hoc numbers.
class AppSpace {
  AppSpace._();
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
  static const huge = 40.0;
  static const page = 16.0;
}

class AppRadius {
  AppRadius._();
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 26.0;
  static const sheet = 28.0;
  static const pill = 999.0;
}

/// Soft, ink-tinted elevation. Shadows are sparse — hairlines do the work.
class AppShadows {
  AppShadows._();
  static const card = [
    BoxShadow(color: Color(0x0F07111F), blurRadius: 16, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x0A07111F), blurRadius: 3, offset: Offset(0, 1)),
  ];
  static const raised = [
    BoxShadow(color: Color(0x1A07111F), blurRadius: 24, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x0F07111F), blurRadius: 4, offset: Offset(0, 2)),
  ];
  static const bar = [
    BoxShadow(color: Color(0x1407111F), blurRadius: 20, offset: Offset(0, -4)),
  ];
  static const cta = [
    BoxShadow(color: Color(0x401B7A2E), blurRadius: 18, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x1F0B3D1E), blurRadius: 4, offset: Offset(0, 2)),
  ];
  static const hero = [
    BoxShadow(color: Color(0x380B3D1E), blurRadius: 30, offset: Offset(0, 16)),
    BoxShadow(color: Color(0x1F0B3D1E), blurRadius: 6, offset: Offset(0, 3)),
  ];
  static const tile = [
    BoxShadow(color: Color(0x140B3D1E), blurRadius: 12, offset: Offset(0, 4)),
  ];
}

/// Brand gradients. Depth comes from one hue family: forest → primary → leaf.
class AppGradients {
  AppGradients._();

  /// Deep forest panel (hero slides, premium headers).
  static const deep = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF072B14), AppColors.blueDeep, AppColors.blueDark],
    stops: [0.0, 0.55, 1.0],
  );

  /// Bright leaf sweep used for winning actions and progress.
  static const leaf = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.blueDark, AppColors.blue, AppColors.sky],
    stops: [0.0, 0.55, 1.0],
  );

  /// Left-to-right scrim laid over hero photography (9.5:1 text contrast).
  static const heroScrim = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFA0B3D1E),
      Color(0xE60B3D1E),
      Color(0x9914532D),
      Color(0x0014532D),
    ],
    stops: [0.0, 0.34, 0.66, 0.92],
  );

  /// Top-down canvas wash so white cards lift off the page.
  static const wash = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.iceMute, AppColors.paper],
    stops: [0.0, 1.0],
  );
}

/// Motion identity: 150–560ms, ease-out curves, transform/opacity only.
class AppMotion {
  AppMotion._();
  static const quick = Duration(milliseconds: 160);
  static const standard = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 320);
  static const hero = Duration(milliseconds: 560);
  static const celebration = Duration(milliseconds: 900);
  static const curve = Cubic(0.2, 0, 0, 1);
  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const staggerStep = 40;
}

/// Typography: Bricolage Grotesque (display) + Manrope (UI, tabular figures).
/// Noto Sans Telugu is the bundled fallback for Telugu glyphs and local names.
class AppText {
  AppText._();

  static const _display = 'BricolageGrotesque';
  static const _ui = 'Manrope';
  static const _fallback = ['NotoSansTelugu', 'NotoSansDevanagari', 'Manrope'];
  static const _tnums = [FontFeature.tabularFigures()];

  static const displayHero = TextStyle(
      fontFamily: _display,
      fontFamilyFallback: _fallback,
      fontSize: 32,
      fontWeight: FontWeight.w800,
      height: 1.04,
      letterSpacing: -0.6,
      color: AppColors.textPrimary);
  static const display = TextStyle(
      fontFamily: _display,
      fontFamilyFallback: _fallback,
      fontSize: 28,
      fontWeight: FontWeight.w800,
      height: 1.08,
      letterSpacing: -0.4,
      color: AppColors.textPrimary);
  static const title = TextStyle(
      fontFamily: _display,
      fontFamilyFallback: _fallback,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.15,
      letterSpacing: -0.2,
      color: AppColors.textPrimary);
  static const section = TextStyle(
      fontFamily: _display,
      fontFamilyFallback: _fallback,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -0.1,
      color: AppColors.textPrimary);
  static const subsection = TextStyle(
      fontFamily: _display,
      fontFamilyFallback: _fallback,
      fontSize: 17,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: AppColors.textPrimary);
  static const cardTitle = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 15.5,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: AppColors.textPrimary);
  static const body = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 15,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: AppColors.textPrimary);
  static const bodyStrong = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 15,
      fontWeight: FontWeight.w700,
      height: 1.45,
      color: AppColors.textPrimary);
  static const bodyMuted = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: AppColors.textSecondary);
  static const caption = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: AppColors.textSecondary);
  static const overline = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 1.1,
      color: AppColors.textSecondary);
  static const price = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 17,
      fontWeight: FontWeight.w800,
      height: 1.15,
      letterSpacing: -0.2,
      fontFeatures: _tnums,
      color: AppColors.textPrimary);
  static const priceLarge = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 26,
      fontWeight: FontWeight.w800,
      height: 1.1,
      letterSpacing: -0.4,
      fontFeatures: _tnums,
      color: AppColors.textPrimary);

  /// Display line used on dark hero photography.
  static const hero = TextStyle(
      fontFamily: _display,
      fontFamilyFallback: _fallback,
      fontSize: 26,
      fontWeight: FontWeight.w800,
      height: 1.04,
      letterSpacing: -0.4,
      color: AppColors.onDark);
  static const button = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 15.5,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.1);
  static const label = TextStyle(
      fontFamily: _ui,
      fontFamilyFallback: _fallback,
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: AppColors.textPrimary);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.light(
    primary: AppColors.blue,
    onPrimary: AppColors.onDark,
    primaryContainer: AppColors.iceDeep,
    onPrimaryContainer: AppColors.blueDark,
    secondary: AppColors.sky,
    onSecondary: AppColors.ink,
    secondaryContainer: AppColors.iceDeep,
    onSecondaryContainer: AppColors.blueDark,
    tertiary: AppColors.blueDark,
    onTertiary: AppColors.onDark,
    surface: AppColors.paper,
    onSurface: AppColors.textPrimary,
    surfaceContainer: AppColors.ice,
    surfaceContainerHigh: AppColors.iceDeep,
    surfaceContainerLow: AppColors.paper,
    surfaceContainerLowest: AppColors.paper,
    onSurfaceVariant: AppColors.textSecondary,
    outline: AppColors.hairlineStrong,
    outlineVariant: AppColors.hairline,
    error: AppColors.error,
    onError: AppColors.onDark,
    shadow: AppColors.ink,
    scrim: AppColors.scrim,
  );

  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );

  const textTheme = TextTheme(
    displayLarge: AppText.displayHero,
    displayMedium: AppText.display,
    displaySmall: AppText.title,
    headlineLarge: AppText.display,
    headlineMedium: AppText.title,
    headlineSmall: AppText.section,
    titleLarge: AppText.section,
    titleMedium: AppText.subsection,
    titleSmall: AppText.cardTitle,
    bodyLarge: AppText.body,
    bodyMedium: AppText.bodyMuted,
    bodySmall: AppText.caption,
    labelLarge: AppText.button,
    labelMedium: AppText.label,
    labelSmall: AppText.caption,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Manrope',
    fontFamilyFallback: const ['NotoSansTelugu'],
    scaffoldBackgroundColor: AppColors.ice,
    canvasColor: AppColors.ice,
    splashFactory: InkSparkle.splashFactory,
    textTheme: textTheme,
    primaryTextTheme: textTheme.apply(
        bodyColor: AppColors.onDark, displayColor: AppColors.onDark),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: AppPageTransitionsBuilder(),
        TargetPlatform.iOS: AppPageTransitionsBuilder(),
      },
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.ice,
      foregroundColor: AppColors.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        fontFamily: 'BricolageGrotesque',
        fontFamilyFallback: ['NotoSansTelugu', 'Manrope'],
        color: AppColors.textPrimary,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
      iconTheme: IconThemeData(color: AppColors.textPrimary, size: 24),
    ),
    cardTheme: CardThemeData(
      color: AppColors.paper,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.hairline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.blue,
        foregroundColor: AppColors.onDark,
        disabledBackgroundColor: AppColors.hairline,
        disabledForegroundColor: AppColors.textTertiary,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md)),
        textStyle: AppText.button,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.blueDark,
        backgroundColor: AppColors.paper,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: const BorderSide(color: AppColors.hairlineStrong, width: 1.2),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md)),
        textStyle: AppText.button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.blueDark,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.textPrimary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(AppColors.hairlineStrong),
      enabledBorder: border(AppColors.hairlineStrong),
      focusedBorder: border(AppColors.blue, 1.6),
      errorBorder: border(AppColors.error, 1.4),
      focusedErrorBorder: border(AppColors.error, 1.8),
      labelStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600),
      floatingLabelStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: AppColors.blueDark,
          fontWeight: FontWeight.w700),
      hintStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: AppColors.textTertiary,
          fontWeight: FontWeight.w500),
      helperStyle: AppText.caption,
      errorStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: AppColors.error,
          fontWeight: FontWeight.w600,
          fontSize: 12.5),
      prefixIconColor: AppColors.blueDark,
      suffixIconColor: AppColors.textSecondary,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFFE8F5E9),
      selectedColor: AppColors.ink,
      disabledColor: AppColors.iceDeep,
      labelStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: ['NotoSansTelugu', 'NotoSansDevanagari'],
          fontWeight: FontWeight.w800,
          fontSize: 15,
          color: AppColors.ink),
      secondaryLabelStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: ['NotoSansTelugu', 'NotoSansDevanagari'],
          fontWeight: FontWeight.w800,
          fontSize: 15,
          color: Colors.white),
      side: const BorderSide(color: Color(0xFF2E7D32), width: 1.2),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill)),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.iceDeep,
      elevation: 0,
      height: 70,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? AppColors.blue
              : AppColors.textTertiary,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Manrope',
          fontSize: 11.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: states.contains(WidgetState.selected)
              ? AppColors.blueDark
              : AppColors.textTertiary,
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.hairline,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: AppColors.onDark,
          fontWeight: FontWeight.w600,
          fontSize: 14),
      actionTextColor: AppColors.skyOnDark,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md)),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg)),
      titleTextStyle: AppText.title,
      contentTextStyle: AppText.body,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.blueDark,
      textColor: AppColors.textPrimary,
      titleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary),
      subtitleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.blue,
      linearTrackColor: AppColors.iceDeep,
      circularTrackColor: AppColors.iceDeep,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      textStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: AppColors.onDark,
          fontSize: 12,
          fontWeight: FontWeight.w600),
    ),
  );
}

/// Shared page transition: 10px rise + fade, 240ms, ease-out. Hero
/// transitions still own spatial continuity for products.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.of(context).disableAnimations) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.018), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }
}

/// True when the user asked the OS for reduced motion.
bool reducedMotion(BuildContext context) =>
    MediaQuery.of(context).disableAnimations;

Duration motionDuration(BuildContext context, int milliseconds) =>
    reducedMotion(context)
        ? Duration.zero
        : Duration(milliseconds: milliseconds);

Duration motionOf(BuildContext context, Duration duration) =>
    reducedMotion(context) ? Duration.zero : duration;
