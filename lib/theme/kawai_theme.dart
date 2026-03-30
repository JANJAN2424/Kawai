import 'package:flutter/material.dart';

class KawAIColors {
  static const Color deepTeal = Color(0xFF123D4A);
  static const Color oceanTeal = Color(0xFF1D5560);
  static const Color jade = Color(0xFF2A7A72);
  static const Color mint = Color(0xFFE2F1EA);
  static const Color mist = Color(0xFFF5FBF7);
  static const Color cream = Color(0xFFFFF7E8);
  static const Color gold = Color(0xFFC59A3C);
  static const Color softGold = Color(0xFFE8D29C);
  static const Color ink = Color(0xFF18343E);
  static const Color mutedInk = Color(0xFF5E757C);
}

class KawAIGradients {
  static const LinearGradient appBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF113B47),
      Color(0xFF2A7068),
      Color(0xFFE4F1E8),
      Color(0xFFFFF8EA),
    ],
    stops: [0.0, 0.28, 0.68, 1.0],
  );

  static const LinearGradient hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF143B46), Color(0xFF1B5560), Color(0xFF245E55)],
  );

  static const LinearGradient emerald = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1D605A), Color(0xFF205D50), Color(0xFF16474A)],
  );

  static const LinearGradient gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF3E0B1), Color(0xFFE0B96A), Color(0xFFC59435)],
  );
}

class KawAIShadows {
  static List<BoxShadow> get glass => [
    BoxShadow(
      color: KawAIColors.deepTeal.withOpacity(0.12),
      blurRadius: 32,
      offset: const Offset(0, 18),
    ),
    BoxShadow(
      color: Colors.white.withOpacity(0.18),
      blurRadius: 10,
      offset: const Offset(-4, -4),
    ),
  ];

  static List<BoxShadow> get soft => [
    BoxShadow(
      color: KawAIColors.deepTeal.withOpacity(0.1),
      blurRadius: 24,
      offset: const Offset(0, 14),
    ),
  ];
}

class KawAITheme {
  static ThemeData build() {
    final base = ThemeData(useMaterial3: true);
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: KawAIColors.deepTeal,
          primary: KawAIColors.deepTeal,
          secondary: KawAIColors.gold,
          tertiary: KawAIColors.jade,
          surface: Colors.white,
          brightness: Brightness.light,
        ).copyWith(
          onPrimary: Colors.white,
          onSecondary: KawAIColors.ink,
          onSurface: KawAIColors.ink,
          surfaceContainerHighest: KawAIColors.mint,
          outline: Colors.white.withOpacity(0.55),
          shadow: KawAIColors.deepTeal.withOpacity(0.12),
        );

    final textTheme = base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        color: KawAIColors.ink,
        letterSpacing: -0.6,
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        color: KawAIColors.ink,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: KawAIColors.ink,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: KawAIColors.ink,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(
        color: KawAIColors.ink,
        height: 1.45,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        color: KawAIColors.mutedInk,
        height: 1.45,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
    );

    return base.copyWith(
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: KawAIColors.mist,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: const AppBarTheme(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: KawAIColors.ink,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        },
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: KawAIColors.deepTeal,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: KawAIColors.deepTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: KawAIColors.deepTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: KawAIColors.deepTeal,
          side: BorderSide(color: KawAIColors.deepTeal.withOpacity(0.2)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white.withOpacity(0.78),
        disabledColor: KawAIColors.mint,
        selectedColor: KawAIColors.softGold.withOpacity(0.45),
        side: BorderSide(color: Colors.white.withOpacity(0.6)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        labelStyle: textTheme.labelMedium?.copyWith(
          color: KawAIColors.deepTeal,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withOpacity(0.86),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: KawAIColors.mutedInk.withOpacity(0.8),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.55)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.55)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: KawAIColors.gold, width: 1.4),
        ),
      ),
      dividerColor: Colors.white.withOpacity(0.5),
    );
  }
}
