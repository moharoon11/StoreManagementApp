import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Unified visual tokens matching the crisp white + magenta + green design
/// established across Sell, Products, and Categories.
abstract final class AppColors {
  static const ink = Color(0xFF171A1F);
  static const canvas = Color(0xFFF8F9FB);
  static const surface = Color(0xFFFFFFFF);
  static const brand = Color(0xFFE11D6D);
  static const brandDeep = Color(0xFFBE185D);
  static const brandSoft = Color(0xFFFDECF3);
  static const lavenderSoft = Color(0xFFF5EEFB);
  static const cobalt = Color(0xFF7C3AED);
  static const aqua = Color(0xFF1B8A3D);
  static const sage = Color(0xFF1B8A3D);
  static const clay = Color(0xFFDB2777);
  static const line = Color(0xFFECEEF2);
  static const borderStrong = Color(0xFFE6E9EE);
  static const muted = Color(0xFF6B7280);
  static const cream = Color(0xFFF8F9FB);
  static const fog = Color(0xFFF4F5F7);

  // Backward-compatible aliases used by existing screens.
  static const bronze = brand;
  static const bronzeDeep = brandDeep;
}

abstract final class AppTheme {
  static ThemeData get light => _build(
        brightness: Brightness.light,
        seed: AppColors.brand,
        primary: AppColors.brand,
        onPrimary: Colors.white,
        secondary: AppColors.cobalt,
        tertiary: AppColors.sage,
        canvas: AppColors.canvas,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
        line: AppColors.line,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color seed,
    required Color primary,
    required Color onPrimary,
    required Color secondary,
    required Color tertiary,
    required Color canvas,
    required Color surface,
    required Color onSurface,
    required Color line,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    ).copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: AppColors.brandSoft,
      onPrimaryContainer: AppColors.brandDeep,
      secondary: secondary,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.lavenderSoft,
      onSecondaryContainer: AppColors.cobalt,
      tertiary: tertiary,
      onTertiary: Colors.white,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.borderStrong,
      outlineVariant: line,
      error: const Color(0xFFDC2626),
      errorContainer: const Color(0xFFFEE2E2),
      shadow: Colors.black,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: surface,
      surfaceContainerLow: AppColors.canvas,
      surfaceContainer: AppColors.fog,
      surfaceContainerHigh: AppColors.line,
      surfaceContainerHighest: AppColors.fog,
    );

    final base = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData(brightness: brightness).textTheme,
    ).apply(
      bodyColor: onSurface,
      displayColor: onSurface,
    );

    TextStyle display(double size) => GoogleFonts.plusJakartaSans(
          fontSize: size,
          fontWeight: FontWeight.w800,
          height: 1.08,
          letterSpacing: -0.6,
          color: onSurface,
        );

    final textTheme = base.copyWith(
      displayLarge: display(44),
      displayMedium: display(36),
      displaySmall: display(30),
      headlineLarge: display(26),
      headlineMedium: display(23),
      headlineSmall: display(20),
      titleLarge: GoogleFonts.plusJakartaSans(
        color: onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        height: 1.2,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        color: onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.28,
      ),
      titleSmall: GoogleFonts.plusJakartaSans(
        color: onSurface,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      bodyLarge: GoogleFonts.plusJakartaSans(
        color: onSurface,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        height: 1.48,
      ),
      bodyMedium: GoogleFonts.plusJakartaSans(
        color: onSurface,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        height: 1.45,
      ),
      bodySmall: GoogleFonts.plusJakartaSans(
        color: AppColors.muted,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.4,
      ),
      labelLarge: GoogleFonts.plusJakartaSans(
        color: onSurface,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      labelMedium: GoogleFonts.plusJakartaSans(
        color: onSurface,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
      ),
      labelSmall: GoogleFonts.plusJakartaSans(
        color: AppColors.muted,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.borderStrong),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: canvas,
      canvasColor: surface,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
        shape: const Border(
          bottom: BorderSide(color: AppColors.line, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.fog,
        labelStyle: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
        hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
        prefixIconColor: AppColors.muted,
        suffixIconColor: AppColors.muted,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: inputBorder,
        enabledBorder: inputBorder,
        disabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: .18),
        selectionHandleColor: primary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onSurface,
          backgroundColor: surface,
          side: const BorderSide(color: AppColors.borderStrong),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          minimumSize: const Size(0, 34),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: onSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: AppColors.brandSoft,
        secondarySelectedColor: AppColors.brandSoft,
        side: const BorderSide(color: AppColors.borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: textTheme.labelMedium!,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.muted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.line),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.brandSoft,
        height: 62,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall!.copyWith(
            color: selected ? primary : AppColors.muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            letterSpacing: 0.1,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : AppColors.muted,
            size: 22,
          );
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : AppColors.line,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.borderStrong),
          ),
          foregroundColor: WidgetStatePropertyAll(onSurface),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.brandSoft
                : surface,
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: AppColors.brandSoft,
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(999),
        thickness: WidgetStateProperty.all(6),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged)) {
            return primary.withValues(alpha: .8);
          }
          return AppColors.muted.withValues(alpha: .32);
        }),
      ),
    );
  }
}
