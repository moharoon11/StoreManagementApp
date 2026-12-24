import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/app_theme.dart';

/// Dedicated theme & color customisation screen opened from the More settings
/// side drawer. Changes apply live across the entire app and persist on-device.
class ThemeSettingsView extends StatelessWidget {
  const ThemeSettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Themes & Colors'),
        actions: [
          TextButton(
            onPressed: provider.resetTheme,
            child: const Text('Reset'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _LivePreviewCard(
            primary: scheme.primary,
            onPrimary: scheme.onPrimary,
            secondary: scheme.secondary,
            onSecondary: scheme.onSecondary,
            surface: scheme.surface,
            divider: scheme.outlineVariant,
            textPrimary: scheme.onSurface,
            textSecondary: scheme.onSurfaceVariant,
            primarySoft: scheme.primaryContainer,
          ),
          const SizedBox(height: 24),
          _SectionHeading('THEME STYLE', textTheme, scheme),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < AppThemeStyle.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _ThemeStyleCard(
                    style: AppThemeStyle.values[i],
                    selected: provider.themeStyle == AppThemeStyle.values[i],
                    primary: scheme.primary,
                    onTap: () => provider.setThemeStyle(AppThemeStyle.values[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          _SectionHeading('PRIMARY COLOR', textTheme, scheme),
          const SizedBox(height: 4),
          Text(
            'Used for buttons, active tabs, selected categories, and cart bar.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          _ColorSwatchGrid(
            options: AppThemePresets.primaryOptions,
            selectedColor: provider.primaryColor,
            onSelect: provider.setPrimaryColor,
          ),
          const SizedBox(height: 24),
          _SectionHeading('SECONDARY COLOR', textTheme, scheme),
          const SizedBox(height: 4),
          Text(
            'Used for price pills, positive trends, and secondary highlights.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          _ColorSwatchGrid(
            options: AppThemePresets.secondaryOptions,
            selectedColor: provider.secondaryColor,
            onSelect: provider.setSecondaryColor,
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.label, this.textTheme, this.scheme);

  final String label;
  final TextTheme textTheme;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: textTheme.labelSmall?.copyWith(
        color: scheme.onSurfaceVariant,
        letterSpacing: 1.0,
      ),
    );
  }
}

class _LivePreviewCard extends StatelessWidget {
  const _LivePreviewCard({
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.surface,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.primarySoft,
  });

  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color onSecondary;
  final Color surface;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color primarySoft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: primarySoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: primary.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'Most Sold',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: secondary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '₹120',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: onSecondary,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: primary, width: 1.3),
                ),
                child: Icon(Icons.add_rounded, size: 18, color: primary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Live theme preview',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'See how your headers, price pills, and cart button look.',
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shopping_cart_outlined, size: 16, color: onPrimary),
                const SizedBox(width: 6),
                Text(
                  'Cart',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: onPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: onPrimary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '3',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeStyleCard extends StatelessWidget {
  const _ThemeStyleCard({
    required this.style,
    required this.selected,
    required this.primary,
    required this.onTap,
  });

  final AppThemeStyle style;
  final bool selected;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final previewBg = switch (style) {
      AppThemeStyle.light => const Color(0xFFF8F9FB),
      AppThemeStyle.dark => const Color(0xFF0F172A),
      AppThemeStyle.warm => const Color(0xFFFAF7F2),
    };
    final previewSurface = switch (style) {
      AppThemeStyle.light => Colors.white,
      AppThemeStyle.dark => const Color(0xFF1E293B),
      AppThemeStyle.warm => Colors.white,
    };
    final previewLine = switch (style) {
      AppThemeStyle.light => const Color(0xFFECEEF2),
      AppThemeStyle.dark => const Color(0xFF334155),
      AppThemeStyle.warm => const Color(0xFFE9E2D7),
    };

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? primary : scheme.outlineVariant,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 54,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: previewBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: previewLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 16,
                            decoration: BoxDecoration(
                              color: previewSurface,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: primary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: 16,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: previewSurface,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      style.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? primary : scheme.onSurface,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_circle_rounded, size: 16, color: primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorSwatchGrid extends StatelessWidget {
  const _ColorSwatchGrid({
    required this.options,
    required this.selectedColor,
    required this.onSelect,
  });

  final List<ThemeColorOption> options;
  final Color selectedColor;
  final ValueChanged<Color> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final option in options)
          InkWell(
            onTap: () => onSelect(option.color),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: selectedColor.toARGB32() == option.color.toARGB32()
                    ? option.color.withValues(alpha: 0.10)
                    : scheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selectedColor.toARGB32() == option.color.toARGB32()
                      ? option.color
                      : scheme.outlineVariant,
                  width: selectedColor.toARGB32() == option.color.toARGB32()
                      ? 1.6
                      : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: option.color,
                      shape: BoxShape.circle,
                    ),
                    child: selectedColor.toARGB32() == option.color.toARGB32()
                        ? const Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: Colors.white,
                          )
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    option.name,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
