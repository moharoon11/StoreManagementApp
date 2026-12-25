import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Three visual theme styles selectable from Settings → Themes & Colors.
enum AppThemeStyle {
  light('Light', 'Crisp white workspace'),
  dark('Dark', 'Easy on the eyes at night'),
  warm('Warm', 'Soft alabaster tone');

  const AppThemeStyle(this.label, this.subtitle);

  final String label;
  final String subtitle;

  static AppThemeStyle fromName(String? value) =>
      AppThemeStyle.values.firstWhere(
        (style) => style.name == value,
        orElse: () => AppThemeStyle.light,
      );
}

class ThemeColorOption {
  const ThemeColorOption(this.name, this.color);

  final String name;
  final Color color;
}

/// Curated primary & secondary accent choices for store owners.
abstract final class AppThemePresets {
  static const defaultPrimary = Color(0xFF2563EB); // Royal Indigo Blue
  static const defaultSecondary = Color(0xFF1B8A3D); // Crisp Retail Green

  static const List<ThemeColorOption> primaryOptions = [
    ThemeColorOption('Royal Blue', Color(0xFF2563EB)),
    ThemeColorOption('Deep Violet', Color(0xFF6D28D9)),
    ThemeColorOption('Emerald', Color(0xFF059669)),
    ThemeColorOption('Teal', Color(0xFF0F766E)),
    ThemeColorOption('Orange', Color(0xFFEA580C)),
    ThemeColorOption('Rose', Color(0xFFE11D6D)),
    ThemeColorOption('Slate', Color(0xFF111827)),
  ];

  static const List<ThemeColorOption> secondaryOptions = [
    ThemeColorOption('Green', Color(0xFF1B8A3D)),
    ThemeColorOption('Teal', Color(0xFF0D9488)),
    ThemeColorOption('Violet', Color(0xFF7C3AED)),
    ThemeColorOption('Blue', Color(0xFF2563EB)),
    ThemeColorOption('Amber', Color(0xFFD97706)),
    ThemeColorOption('Slate', Color(0xFF475569)),
  ];
}

/// Shared visual tokens (defaults match Light + Royal Blue + Green).
abstract final class AppColors {
  static const ink = Color(0xFF171A1F);
  static const canvas = Color(0xFFF8F9FB);
  static const surface = Color(0xFFFFFFFF);
  static const brand = AppThemePresets.defaultPrimary;
  static const brandDeep = Color(0xFF1D4ED8);
  static const brandSoft = Color(0xFFEFF6FF);
  static const lavenderSoft = Color(0xFFF3F4F6);
  static const cobalt = AppThemePresets.defaultPrimary;
  static const aqua = AppThemePresets.defaultSecondary;
  static const sage = AppThemePresets.defaultSecondary;
  static const clay = Color(0xFF3B82F6);
  static const line = Color(0xFFECEEF2);
  static const borderStrong = Color(0xFFE2E6EC);
  static const muted = Color(0xFF6B7280);
  static const cream = Color(0xFFF8F9FB);
  static const fog = Color(0xFFF4F5F7);

  // Backward-compatible aliases.
  static const bronze = brand;
  static const bronzeDeep = brandDeep;
}

abstract final class AppTheme {
  static ThemeData get light => build();

  static ThemeData build({
    AppThemeStyle style = AppThemeStyle.light,
    Color primaryColor = AppThemePresets.defaultPrimary,
    Color secondaryColor = AppThemePresets.defaultSecondary,
  }) {
    final isDark = style == AppThemeStyle.dark;
    final isWarm = style == AppThemeStyle.warm;

    // Ensure Charcoal primary stays clearly visible on dark surfaces.
    final resolvedPrimary = isDark && primaryColor.computeLuminance() < 0.08
        ? const Color(0xFF60A5FA)
        : primaryColor;
    final resolvedSecondary = isDark && secondaryColor.computeLuminance() < 0.08
        ? const Color(0xFF34D399)
        : secondaryColor;

    final canvas = isDark
        ? const Color(0xFF0F172A)
        : isWarm
            ? const Color(0xFFFAF7F2)
            : const Color(0xFFF8F9FB);
    final surface = isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFFFFFFF);
    final onSurface = isDark
        ? const Color(0xFFF1F5F9)
        : isWarm
            ? const Color(0xFF1F1D1A)
            : const Color(0xFF171A1F);
    final muted = isDark
        ? const Color(0xFF94A3B8)
        : isWarm
            ? const Color(0xFF6E675E)
            : const Color(0xFF6B7280);
    final line = isDark
        ? const Color(0xFF334155)
        : isWarm
            ? const Color(0xFFE9E2D7)
            : const Color(0xFFECEEF2);
    final borderStrong = isDark
        ? const Color(0xFF475569)
        : isWarm
            ? const Color(0xFFDDD4C6)
            : const Color(0xFFE2E6EC);
    final fog = isDark
        ? const Color(0xFF273449)
        : isWarm
            ? const Color(0xFFF3EFE8)
            : const Color(0xFFF4F5F7);

    final primaryContainer = isDark
        ? resolvedPrimary.withValues(alpha: 0.22)
        : resolvedPrimary.withValues(alpha: 0.10);
    final secondaryContainer = isDark
        ? resolvedSecondary.withValues(alpha: 0.22)
        : resolvedSecondary.withValues(alpha: 0.10);
    final onPrimary = resolvedPrimary.computeLuminance() > 0.55
        ? const Color(0xFF111827)
        : Colors.white;
    final onSecondary = resolvedSecondary.computeLuminance() > 0.55
        ? const Color(0xFF111827)
        : Colors.white;
    final error = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    final errorContainer = isDark
        ? const Color(0xFF450A0A)
        : const Color(0xFFFEE2E2);

    final brightness = isDark ? Brightness.dark : Brightness.light;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: resolvedPrimary,
      brightness: brightness,
    ).copyWith(
      primary: resolvedPrimary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: isDark ? Colors.white : resolvedPrimary,
      secondary: resolvedSecondary,
      onSecondary: onSecondary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: isDark ? Colors.white : resolvedSecondary,
      tertiary: resolvedSecondary,
      onTertiary: onSecondary,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: muted,
      outline: borderStrong,
      outlineVariant: line,
      error: error,
      errorContainer: errorContainer,
      shadow: Colors.black,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: surface,
      surfaceContainerLow: canvas,
      surfaceContainer: fog,
      surfaceContainerHigh: line,
      surfaceContainerHighest: fog,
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
        color: muted,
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
        color: muted,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: borderStrong),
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
        shape: Border(
          bottom: BorderSide(color: line, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: line),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: line),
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
        backgroundColor: isDark ? const Color(0xFF334155) : const Color(0xFF171A1F),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fog,
        labelStyle: textTheme.bodyMedium?.copyWith(color: muted),
        hintStyle: textTheme.bodyMedium?.copyWith(color: muted),
        prefixIconColor: muted,
        suffixIconColor: muted,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: inputBorder,
        enabledBorder: inputBorder,
        disabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: resolvedPrimary, width: 1.4),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: resolvedPrimary,
        selectionColor: resolvedPrimary.withValues(alpha: .18),
        selectionHandleColor: resolvedPrimary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: resolvedPrimary,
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
          backgroundColor: resolvedPrimary,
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
          side: BorderSide(color: borderStrong),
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
          foregroundColor: resolvedPrimary,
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
        selectedColor: primaryContainer,
        secondarySelectedColor: primaryContainer,
        side: BorderSide(color: borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: textTheme.labelMedium!,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: muted,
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
          side: BorderSide(color: line),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryContainer,
        height: 62,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall!.copyWith(
            color: selected ? resolvedPrimary : muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            letterSpacing: 0.1,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? resolvedPrimary : muted,
            size: 22,
          );
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? resolvedPrimary
              : line,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide(color: borderStrong)),
          foregroundColor: WidgetStatePropertyAll(onSurface),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? primaryContainer
                : surface,
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: resolvedPrimary,
        linearTrackColor: primaryContainer,
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(999),
        thickness: WidgetStateProperty.all(6),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged)) {
            return resolvedPrimary.withValues(alpha: .8);
          }
          return muted.withValues(alpha: .32);
        }),
      ),
    );
  }
}
