import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';
import '../models/island_event.dart';
import 'amber_diamond_badge.dart';
import 'antigravity_logo.dart';

/// Restrained obsidian Dynamic Island pill with pure silver micro-rim,
/// Antigravity arch mark, crisp ellipsis, and pure white tabular count.
class DynamicIslandPill extends StatelessWidget {
  const DynamicIslandPill({
    super.key,
    required this.event,
    required this.expanded,
    required this.onTap,
    this.logoStyle = AntigravityLogoStyle.fullColor,
    this.isAndroidCapsule = false,
  });

  final IslandEvent? event;
  final bool expanded;
  final VoidCallback onTap;
  final AntigravityLogoStyle logoStyle;
  final bool isAndroidCapsule;

  @override
  Widget build(BuildContext context) {
    final active = event;
    final hasEvent = active != null;

    return Semantics(
      button: true,
      label: hasEvent
          ? 'Antigravity 灵动岛：${active.compactLeading} ${active.compactTrailing}'
          : 'Antigravity 灵动岛：待命中',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          constraints: BoxConstraints(
            minWidth: hasEvent ? 196 : 110,
            maxWidth: hasEvent ? (expanded ? 248 : 226) : 132,
          ),
          height: hasEvent ? 36 : 32,
          padding: EdgeInsets.symmetric(horizontal: hasEvent ? 10 : 12),
          decoration: BoxDecoration(
            color: const Color(0xFF07080A),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: isAndroidCapsule ? 0.22 : 0.14),
              width: 0.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D000000),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: hasEvent
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IslandStatusGlyph(
                      kind: active.kind,
                      logoStyle: logoStyle,
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        active.compactLeading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFF6F5F2),
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                    if (active.compactTrailing.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Text(
                        active.compactTrailing,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AntigravityLogoMark(
                      style: logoStyle,
                      isDark: true,
                      size: 15,
                    ),
                    const SizedBox(width: 7),
                    const Text(
                      '待命中',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFD0CFCB),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
