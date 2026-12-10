import 'package:material_ui/material_ui.dart';

class AppTheme {
  const AppTheme._();

  static const Color _ink = Color(0xFF171614);
  static const Color _paper = Color(0xFFFFFDF7);
  static const Color _darkPaper = Color(0xFF0A0A09);
  static const Color _amber = Color(0xFFFFC64A);

  static ThemeData get light {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF006B5B),
      brightness: Brightness.light,
    ).copyWith(
      surface: _paper,
      primary: const Color(0xFF006B5B),
      secondary: const Color(0xFF7A4F00),
      outline: const Color(0xFF7A766C),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: _paper,
      appBarTheme: AppBarTheme(
        backgroundColor: _paper,
        foregroundColor: _ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: _ink,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE7E1D3)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFFF3EEE2),
        selectedColor: const Color(0xFFDCEFE9),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        labelStyle: const TextStyle(color: _ink),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFFE7E1D3)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD8D1C0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD8D1C0)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData get dark {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: _amber,
      brightness: Brightness.dark,
    ).copyWith(
      surface: _darkPaper,
      primary: _amber,
      onPrimary: Colors.black,
      secondary: const Color(0xFF7FE3D3),
      onSurface: const Color(0xFFF5F3EC),
      outline: const Color(0xFF6A665D),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: _darkPaper,
      appBarTheme: const AppBarTheme(
        backgroundColor: _darkPaper,
        foregroundColor: Color(0xFFF5F3EC),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Color(0xFFF5F3EC),
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF151513),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF2B2A27)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF1D1C1A),
        selectedColor: const Color(0xFF3A2F12),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        labelStyle: const TextStyle(color: Color(0xFFF5F3EC)),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF2B2A27)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF151513),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF3B3934)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF3B3934)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
