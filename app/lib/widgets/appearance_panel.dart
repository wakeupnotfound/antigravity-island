import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';
import '../theme/island_theme.dart';
import 'antigravity_logo.dart';

/// Mirrors the Antigravity mobile app's Appearance screen:
/// - `Color scheme`: System / Light / Dark segmented control
/// - `Logo`: Full color / Zenith / Graphite dual Light & Dark tile selector
class AppearancePanel extends StatelessWidget {
  const AppearancePanel({
    super.key,
    required this.colorScheme,
    required this.logoStyle,
    required this.tokens,
    required this.onColorSchemeChanged,
    required this.onLogoStyleChanged,
  });

  final IslandColorScheme colorScheme;
  final AntigravityLogoStyle logoStyle;
  final IslandTokens tokens;
  final ValueChanged<IslandColorScheme> onColorSchemeChanged;
  final ValueChanged<AntigravityLogoStyle> onLogoStyleChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Color scheme',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: tokens.inkMuted,
          ),
        ),
        const SizedBox(height: 8),
        // System | Light | Dark segmented control
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: tokens.inputBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.panelBorder),
          ),
          child: Row(
            children: IslandColorScheme.values.map((scheme) {
              final selected = scheme == colorScheme;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: '主题：${scheme.label}',
                  child: GestureDetector(
                    onTap: () => onColorSchemeChanged(scheme),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: selected
                            ? (tokens.isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : const Color(0xFFFFFFFF))
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: selected && !tokens.isDark
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.07),
                                  blurRadius: 6,
                                  offset: const Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        scheme.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? tokens.inkPrimary : tokens.inkMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '受 iOS / Android 沙盒限制，无法直接读取官方 App 私有设置；选择 System 可随系统明暗自动同步。',
          style: TextStyle(
            fontSize: 11,
            color: tokens.inkMuted.withValues(alpha: 0.9),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Logo',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: tokens.inkMuted,
          ),
        ),
        const SizedBox(height: 8),
        // 3 logo variant cards with dual Light & Dark icon preview tiles (2 per row)
        LayoutBuilder(
          builder: (context, constraints) {
            final spacing = 10.0;
            final cardWidth = ((constraints.maxWidth - spacing) / 2).clamp(132.0, 220.0);
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: AntigravityLogoStyle.values.map((style) {
                final selected = style == logoStyle;
                return _LogoVariantCard(
                  style: style,
                  width: cardWidth,
                  selected: selected,
                  tokens: tokens,
                  onTap: () => onLogoStyleChanged(style),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _LogoVariantCard extends StatelessWidget {
  const _LogoVariantCard({
    required this.style,
    required this.width,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final AntigravityLogoStyle style;
  final double width;
  final bool selected;
  final IslandTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBorder = tokens.isDark
        ? Colors.white.withValues(alpha: 0.65)
        : const Color(0xFF2563EB);
    final tileSize = ((width - 28) / 2).clamp(44.0, 58.0);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: tokens.inputBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? activeBorder : tokens.panelBorder,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AntigravityLogoTile(style: style, isDark: false, size: tileSize, radius: 13),
                AntigravityLogoTile(style: style, isDark: true, size: tileSize, radius: 13),
              ],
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
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: tokens.inkPrimary,
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 4),
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: tokens.isDark
                          ? const Color(0xFFF6F5F2)
                          : const Color(0xFF2563EB),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check,
                      size: 11,
                      color: tokens.isDark ? const Color(0xFF0D0D0D) : Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
