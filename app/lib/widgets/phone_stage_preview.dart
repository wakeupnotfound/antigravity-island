import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';
import '../models/island_event.dart';
import '../theme/island_theme.dart';
import 'dynamic_island_pill.dart';
import 'glowing_notification_card.dart';

enum PreviewSurfaceMode {
  androidOverlay('Android 悬浮窗', '可开启悬浮窗权限在其他 App 上方渲染 Vitra 银光玻璃卡片'),
  iosInApp('iOS App 内', 'App 打开时渲染完整 Vitra 银光边缘与磨砂折射层次'),
  iosSystemIsland('iOS 系统灵动岛', '真实 ActivityKit 约束：顶部黑岛 + 静态细边标准卡片');

  const PreviewSurfaceMode(this.label, this.caption);
  final String label;
  final String caption;
}

/// Interactive phone stage framed over a calm neutral slate/alabaster architectural backdrop
/// so the Vitra frosted glass card refraction reads cleanly in both dark and light modes.
class PhoneStagePreview extends StatefulWidget {
  const PhoneStagePreview({
    super.key,
    required this.event,
    required this.mode,
    required this.tokens,
    required this.logoStyle,
    required this.onModeChanged,
    required this.onReplyTap,
    required this.onDismiss,
  });

  final IslandEvent? event;
  final PreviewSurfaceMode mode;
  final IslandTokens tokens;
  final AntigravityLogoStyle logoStyle;
  final ValueChanged<PreviewSurfaceMode> onModeChanged;
  final VoidCallback onReplyTap;
  final VoidCallback onDismiss;

  @override
  State<PhoneStagePreview> createState() => _PhoneStagePreviewState();
}

class _PhoneStagePreviewState extends State<PhoneStagePreview> {
  bool _islandExpanded = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final enableGlassRim = widget.mode != PreviewSurfaceMode.iosSystemIsland;
    final isAndroid = widget.mode == PreviewSurfaceMode.androidOverlay;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Restrained monochrome surface mode pills
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: PreviewSurfaceMode.values.map((mode) {
            final selected = mode == widget.mode;
            return ChoiceChip(
              label: Text(mode.label),
              selected: selected,
              onSelected: (_) => widget.onModeChanged(mode),
              showCheckmark: false,
              selectedColor: t.isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : const Color(0xFF141619),
              backgroundColor: t.panelBg,
              side: BorderSide(
                color: selected
                    ? (t.isDark ? Colors.white.withValues(alpha: 0.42) : const Color(0xFF141619))
                    : t.panelBorder,
              ),
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? (t.isDark ? t.inkPrimary : const Color(0xFFF6F5F2))
                    : t.inkMuted,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Text(
          widget.mode.caption,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: t.inkMuted),
        ),
        const SizedBox(height: 18),
        // Phone frame
        AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          width: 392,
          height: 700,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            color: t.isDark ? const Color(0xFF0A0B0D) : const Color(0xFF1E2228),
            border: Border.all(
              color: t.isDark
                  ? Colors.white.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.18),
              width: 2.2,
            ),
            boxShadow: [
              BoxShadow(
                color: t.isDark
                    ? const Color(0x99000000)
                    : const Color(0x2E0F172A),
                blurRadius: 42,
                offset: const Offset(0, 20),
              ),
            ],
          ),
          padding: const EdgeInsets.all(8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(42),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _NeutralArchitecturalBackdrop(tokens: t),
                // Soft simulated home screen icons (subtle neutral silhouettes so glass card shines)
                Positioned(
                  left: 34,
                  right: 34,
                  top: 332,
                  child: _SimulatedHomeGrid(tokens: t),
                ),
                Positioned(
                  left: 22,
                  right: 22,
                  bottom: 24,
                  child: _SimulatedAppDock(tokens: t),
                ),
                // Status bar + obsidian Dynamic Island pill
                Positioned(
                  top: 14,
                  left: 20,
                  right: 20,
                  child: _PhoneStatusBar(
                    tokens: t,
                    logoStyle: widget.logoStyle,
                    isAndroid: isAndroid,
                    event: widget.event,
                    expanded: _islandExpanded,
                    onIslandTap: () {
                      if (widget.event == null) return;
                      setState(() => _islandExpanded = !_islandExpanded);
                    },
                  ),
                ),
                // Vitra silver-glass notification card directly beneath the island
                Positioned(
                  top: 66,
                  left: 14,
                  right: 14,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    reverseDuration: const Duration(milliseconds: 110),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, -0.06),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: widget.event != null
                        ? GlowingNotificationCard(
                            key: ValueKey(
                              '${widget.event!.id}-${widget.mode.name}',
                            ),
                            event: widget.event!,
                            tokens: t,
                            logoStyle: widget.logoStyle,
                            enableGlassRim: enableGlassRim,
                            onReplyTap: widget.onReplyTap,
                            onDismiss: widget.onDismiss,
                            compact: true,
                          )
                        : _IdleStageHint(
                            key: const ValueKey('idle-stage'),
                            tokens: t,
                          ),
                  ),
                ),
                // Home indicator
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: Container(
                      width: 126,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: t.isDark
                            ? Colors.white.withValues(alpha: 0.48)
                            : Colors.black.withValues(alpha: 0.34),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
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

class _PhoneStatusBar extends StatelessWidget {
  const _PhoneStatusBar({
    required this.tokens,
    required this.logoStyle,
    required this.isAndroid,
    required this.event,
    required this.expanded,
    required this.onIslandTap,
  });

  final IslandTokens tokens;
  final AntigravityLogoStyle logoStyle;
  final bool isAndroid;
  final IslandEvent? event;
  final bool expanded;
  final VoidCallback onIslandTap;

  @override
  Widget build(BuildContext context) {
    final fg = tokens.isDark ? Colors.white : const Color(0xFF141619);

    return SizedBox(
      height: 38,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            width: 58,
            child: Text(
              '6:37',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: DynamicIslandPill(
                event: event,
                expanded: expanded,
                onTap: onIslandTap,
                logoStyle: logoStyle,
                isAndroidCapsule: isAndroid,
              ),
            ),
          ),
          SizedBox(
            width: 58,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(Icons.wifi, size: 15, color: fg),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: fg.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: fg.withValues(alpha: 0.45),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    '45',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

/// Calm architectural dusk/daylight surface inspired by Vitra's restrained stone showcase.
class _NeutralArchitecturalBackdrop extends StatelessWidget {
  const _NeutralArchitecturalBackdrop({required this.tokens});

  final IslandTokens tokens;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.36, 0.72, 1.0],
          colors: tokens.wallpaperStops,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: -50,
            top: 70,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [tokens.wallpaperOrbA, Colors.transparent],
                ),
              ),
            ),
          ),
          // Soft horizon plane giving frosted glass subtle texture to refract
          Positioned(
            left: -30,
            right: -30,
            top: 195,
            child: Transform.rotate(
              angle: -0.09,
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: tokens.isDark ? 0.09 : 0.42),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -60,
            bottom: 100,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [tokens.wallpaperOrbB, Colors.transparent],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SimulatedHomeGrid extends StatelessWidget {
  const _SimulatedHomeGrid({required this.tokens});

  final IslandTokens tokens;

  @override
  Widget build(BuildContext context) {
    final icons = [
      Icons.code,
      Icons.terminal,
      Icons.cloud_outlined,
      Icons.calendar_today_outlined,
      Icons.chat_bubble_outline,
      Icons.layers_outlined,
      Icons.photo_outlined,
      Icons.settings_outlined,
    ];

    final tileFill = tokens.isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.white.withValues(alpha: 0.52);
    final tileBorder = tokens.isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.06);
    final iconColor = tokens.isDark
        ? Colors.white.withValues(alpha: 0.72)
        : const Color(0xFF333842);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: icons.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 20,
        crossAxisSpacing: 18,
      ),
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            color: tileFill,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: tileBorder),
          ),
          child: Icon(icons[index], color: iconColor, size: 22),
        );
      },
    );
  }
}

class _SimulatedAppDock extends StatelessWidget {
  const _SimulatedAppDock({required this.tokens});

  final IslandTokens tokens;

  @override
  Widget build(BuildContext context) {
    final dockItems = [
      Icons.phone_outlined,
      Icons.explore_outlined,
      Icons.forum_outlined,
      Icons.auto_awesome_outlined,
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: 74,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: tokens.isDark
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.white.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: tokens.isDark
                  ? Colors.white.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.78),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: dockItems
                .map(
                  (icon) => Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: tokens.isDark
                          ? const Color(0xCC1B1F25)
                          : const Color(0xDCFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: tokens.panelBorder),
                    ),
                    child: Icon(icon, color: tokens.inkPrimary, size: 22),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}

class _IdleStageHint extends StatelessWidget {
  const _IdleStageHint({super.key, required this.tokens});

  final IslandTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: tokens.glassTint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.rimOuter),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notifications_none, size: 17, color: tokens.inkMuted),
          const SizedBox(width: 8),
          Text(
            '当前无待确认项，点击模拟按钮推送',
            style: TextStyle(fontSize: 12.5, color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}
