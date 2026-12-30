import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

abstract final class ShedTheme {
  static const Color seed = Color(0xFFE8590C);
  static const Color orange = Color(0xFFD4440C); // dark enough for white text
  static const Color green = Color(0xFF1B7F3B);
  static const Color blue = Color(0xFF1864AB);
  static const Color yellow = Color(0xFFFFD43B);
  static const Color ink = Color(0xFF2B2320);
  static const Color background = Color(0xFFFFF7F0);
  static const Color line = Color(0xFFF1E4DA);

  static const LinearGradient foodGradient = LinearGradient(
    colors: [Color(0xFFD4440C), Color(0xFFB02A1B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient groceryGradient = LinearGradient(
    colors: [Color(0xFF1B7F3B), Color(0xFF0B5F55)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Food is orange and groceries are green everywhere in the app.
  static Color accentFor(VendorType type) => type == VendorType.food ? orange : green;
  static LinearGradient gradientFor(VendorType type) =>
      type == VendorType.food ? foodGradient : groceryGradient;

  static const Color vegGreen = Color(0xFF1B8A3D);
  static const Color nonVegRed = Color(0xFFC92A2A);
  static const Color surfaceTint = Color(0xFFFFEFE2);
  static const Color mutedText = Color(0xFF5F6368);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      primary: orange,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFFFE3D1),
      onPrimaryContainer: const Color(0xFF7A2504),
      secondary: green,
      secondaryContainer: const Color(0xFFFFE3D1),
      onSecondaryContainer: const Color(0xFF7A2504),
      surface: Colors.white,
      onSurface: ink,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: orange,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shadowColor: const Color(0x407A2504),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE8D8CC)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE8D8CC)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: Colors.black26,
        height: 68,
        indicatorColor: orange,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? Colors.white : mutedText,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? orange : mutedText,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: orange,
          selectedForegroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFE8D8CC)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: orange,
        foregroundColor: Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      listTileTheme: const ListTileThemeData(iconColor: orange),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

