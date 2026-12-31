import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';
import '../models/island_event.dart';
import '../theme/island_theme.dart';
import 'antigravity_logo.dart';

/// Restrained status dot color lookup (the only chromatic cue on the card).
Color statusDotColor(IslandEventKind kind, IslandTokens tokens) {
  switch (kind) {
    case IslandEventKind.pending:
      return tokens.dotPending;
    case IslandEventKind.completed:
    case IslandEventKind.resolved:
      return tokens.dotCompleted;
    case IslandEventKind.error:
      return tokens.dotError;
    case IslandEventKind.canceled:
      return tokens.dotCanceled;
  }
}

/// Renders the official Antigravity arch icon inside a theme-matched
/// light (white squircle) or dark (obsidian squircle) tile.
class AntigravityIconTile extends StatelessWidget {
  const AntigravityIconTile({
    super.key,
    required this.kind,
    required this.tokens,
    this.logoStyle = AntigravityLogoStyle.fullColor,
    this.size = 36,
    this.radius = 10,
  });

  final IslandEventKind kind;
  final IslandTokens tokens;
  final AntigravityLogoStyle logoStyle;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return AntigravityLogoTile(
      style: logoStyle,
      isDark: tokens.isDark,
      size: size,
      radius: radius,
    );
  }
}

/// Compact Antigravity arch glyph for the obsidian Dynamic Island pill,
/// paired with a subtle status indicator dot when active.
class IslandStatusGlyph extends StatelessWidget {
  const IslandStatusGlyph({
    super.key,
    required this.kind,
    this.logoStyle = AntigravityLogoStyle.fullColor,
    this.size = 20,
    this.dotColor,
  });

  final IslandEventKind kind;
  final AntigravityLogoStyle logoStyle;
  final double size;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final accent = dotColor ?? statusDotColor(kind, IslandTokens.dark);
    return SizedBox(
      width: size + 2,
      height: size + 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: AntigravityLogoMark(
              style: logoStyle,
              isDark: true,
              size: size,
            ),
          ),
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 6.5,
              height: 6.5,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF07080A), width: 1.1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sync Status Toast-style pill badge: frosted surface + single muted dot + tabular label.
class StatusPillBadge extends StatelessWidget {
  const StatusPillBadge({
    super.key,
    required this.kind,
    required this.label,
    required this.tokens,
  });

  final IslandEventKind kind;
  final String label;
  final IslandTokens tokens;

  @override
  Widget build(BuildContext context) {
    final dot = statusDotColor(kind, tokens);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: tokens.statusPillBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tokens.statusPillBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: tokens.inkPrimary,
              letterSpacing: 0.2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
