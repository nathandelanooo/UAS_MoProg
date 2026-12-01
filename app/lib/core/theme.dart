import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

// Palet warna ShopYu dari UI kit
class AppColors {
  static const onyx = Color(0xFF0A171D); // Warna utama untuk app bar dan teks tebal
  static const wheat = Color(0xFFFFF6E9); // Warna latar dan permukaan
  static const oceanic = Color(0xFF003F47); // Warna kedua untuk elemen aktif dan judul
  static const nectarine = Color(0xFFFFBD76); // Warna aksen untuk tombol utama dan lencana
  static const white = Colors.white;
  static const muted = Color(0xFF6B7478);
  static const border = Color(0xFFE6DED2);
  static const danger = Color(0xFFD64545);
  static const success = Color(0xFF2E8B57);
}

class AppTheme {
  // Membuat tema terang aplikasi
  static ThemeData light() {
    final family = GoogleFonts.poppins().fontFamily;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.oceanic,
      primary: AppColors.onyx,
      onPrimary: Colors.white,
      secondary: AppColors.nectarine,
      onSecondary: AppColors.onyx,
      tertiary: AppColors.oceanic,
      surface: AppColors.white,
      onSurface: AppColors.onyx,
      error: AppColors.danger,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: family);
    final radius = BorderRadius.circular(12);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.wheat,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.wheat,
        foregroundColor: AppColors.onyx,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(color: AppColors.onyx, fontSize: 18, fontWeight: FontWeight.w600),
      ),
      textTheme: base.textTheme.apply(bodyColor: AppColors.onyx, displayColor: AppColors.onyx, fontFamily: family),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.oceanic, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.onyx,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: TextStyle(fontFamily: family, fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.onyx,
          minimumSize: const Size.fromHeight(50),
          side: const BorderSide(color: AppColors.onyx, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: TextStyle(fontFamily: family, fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AppColors.onyx,
        unselectedLabelColor: AppColors.muted,
        indicatorColor: AppColors.nectarine,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: AppColors.border,
        labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        unselectedLabelStyle: TextStyle(fontSize: 13),
        tabAlignment: TabAlignment.start,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.oceanic : AppColors.border,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: AppColors.onyx),
      dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
    );
  }
}
