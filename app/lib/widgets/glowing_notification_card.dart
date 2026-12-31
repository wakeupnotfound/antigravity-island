import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';
import '../models/island_event.dart';
import '../theme/island_theme.dart';
import 'amber_diamond_badge.dart';

/// Restrained optical glass notification card synthesizing:
/// - Vitra Glass Pricing: 26px glass slab, diagonal sheen, top-left thickness bevel,
///   fading 1px rule, and bottom solid pill CTA with circular trailing arrow chip.
/// - Liquid Glass Notification: pure smoked/clear glass + pure silver 1px specular rim
///   (zero neon color halo).
/// - Sync Status Toast: icon tile + title + right status dot pill, hairline divider,
///   context metadata row, and quiet secondary dismiss + primary CTA footer.
class GlowingNotificationCard extends StatefulWidget {
  const GlowingNotificationCard({
    super.key,
    required this.event,
    required this.onReplyTap,
    this.onDismiss,
    this.tokens = IslandTokens.dark,
    this.logoStyle = AntigravityLogoStyle.fullColor,
    this.enableGlassRim = true,
    this.compact = false,
  });

  final IslandEvent event;
  final VoidCallback onReplyTap;
  final VoidCallback? onDismiss;
  final IslandTokens tokens;
  final AntigravityLogoStyle logoStyle;
  final bool enableGlassRim;
  final bool compact;

  @override
  State<GlowingNotificationCard> createState() => _GlowingNotificationCardState();
}

class _GlowingNotificationCardState extends State<GlowingNotificationCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rimController;

  @override
  void initState() {
    super.initState();
    _rimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    )..repeat();
  }

  @override
  void dispose() {
    _rimController.dispose();
    super.dispose();
  }

  String _statusLabel(IslandEvent event) {
    switch (event.kind) {
      case IslandEventKind.pending:
        final count = math.max(1, event.questionCount);
        return '$count 项待确认';
      case IslandEventKind.completed:
      case IslandEventKind.resolved:
        return '已完成';
      case IslandEventKind.error:
        return '需处理';
      case IslandEventKind.canceled:
        return '已中断';
    }
  }

  String _headerSubtitle(IslandEvent event) {
    switch (event.kind) {
      case IslandEventKind.pending:
        return '等待你拍板确认';
      case IslandEventKind.completed:
      case IslandEventKind.resolved:
        return '本轮执行已结束';
      case IslandEventKind.error:
        return event.terminationReason.isNotEmpty
            ? event.terminationReason
            : '执行异常停止';
      case IslandEventKind.canceled:
        return '已由用户取消';
    }
  }

  String _contextMetaLeft(IslandEvent event) {
    if (event.kind == IslandEventKind.pending && event.questionCount > 0) {
      return '${event.project} · 共 ${event.questionCount} 题';
    }
    return event.project;
  }

  String _contextMetaRight(IslandEvent event) {
    if (event.createdAt.isEmpty) return '刚刚';
    final parsed = DateTime.tryParse(event.createdAt)?.toLocal();
    if (parsed == null) return '刚刚';
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final radius = widget.compact ? 24.0 : 26.0;
    final borderRadius = BorderRadius.circular(radius);

    return GestureDetector(
      onVerticalDragEnd: widget.onDismiss == null
          ? null
          : (details) {
              if ((details.primaryVelocity ?? 0) < -180) {
                widget.onDismiss?.call();
              }
            },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: t.cardShadow,
              blurRadius: widget.compact ? 32 : 44,
              spreadRadius: -14,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: AnimatedBuilder(
              animation: _rimController,
              builder: (context, child) {
                final angle = reducedMotion ? 0.6 : _rimController.value * math.pi * 2;
                return CustomPaint(
                  foregroundPainter: _VitraSilverRimPainter(
                    radius: radius,
                    tokens: t,
                    angle: angle,
                    enableShimmer: widget.enableGlassRim,
                  ),
                  child: child,
                );
              },
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  color: t.glassTint,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.34, 0.64, 1.0],
                    colors: t.isDark
                        ? const [
                            Color(0x34FFFFFF),
                            Color(0x10FFFFFF),
                            Color(0x05FFFFFF),
                            Color(0x1EFFFFFF),
                          ]
                        : const [
                            Color(0xD8FFFFFF),
                            Color(0xA6FFFFFF),
                            Color(0x94FFFFFF),
                            Color(0xC2FFFFFF),
                          ],
                  ),
                ),
                child: Stack(
                  children: [
                    // Vitra subtle top-left corner optical sheen
                    if (widget.enableGlassRim)
                      Positioned(
                        left: -20,
                        top: -36,
                        child: IgnorePointer(
                          child: Container(
                            width: 240,
                            height: 110,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  t.glassSheenTop,
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (widget.enableGlassRim)
                      Positioned(
                        right: -30,
                        bottom: -36,
                        child: IgnorePointer(
                          child: Container(
                            width: 190,
                            height: 90,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  t.glassSheenBottom,
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        widget.compact ? 18 : 22,
                        widget.compact ? 18 : 20,
                        widget.compact ? 18 : 22,
                        widget.compact ? 10 : 12,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Row 1 (Sync Status Toast header): icon tile + app title + status dot pill
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              AntigravityIconTile(
                                kind: widget.event.kind,
                                tokens: t,
                                logoStyle: widget.logoStyle,
                                size: widget.compact ? 34 : 38,
                                radius: 10,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Antigravity',
                                      style: TextStyle(
                                        fontSize: widget.compact ? 13.5 : 14,
                                        fontWeight: FontWeight.w600,
                                        color: t.inkPrimary,
                                        height: 1.2,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _headerSubtitle(widget.event),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: widget.compact ? 11.5 : 12,
                                        color: t.inkMuted,
                                        height: 1.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusPillBadge(
                                kind: widget.event.kind,
                                label: _statusLabel(widget.event),
                                tokens: t,
                              ),
                            ],
                          ),
                          SizedBox(height: widget.compact ? 14 : 16),
                          // Vitra fading 1px hairline divider
                          Container(
                            height: 1,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [t.dividerStart, t.dividerEnd],
                              ),
                            ),
                          ),
                          SizedBox(height: widget.compact ? 13 : 15),
                          // Body headline
                          Text(
                            widget.event.headline,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: widget.compact ? 16 : 17.5,
                              fontWeight: FontWeight.w600,
                              color: t.inkPrimary,
                              height: 1.35,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Sync Status Toast context metadata row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  _contextMetaLeft(widget.event),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: t.inkMuted,
                                    fontFamilyFallback: IslandTheme.monoFontFallback,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _contextMetaRight(widget.event),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: t.inkMuted,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: widget.compact ? 14 : 16),
                          // Footer: quiet secondary glass pill + solid Vitra pill CTA with arrow chip
                          Row(
                            children: [
                              if (widget.onDismiss != null) ...[
                                _SecondaryGlassButton(
                                  label: '忽略',
                                  tokens: t,
                                  height: widget.compact ? 42 : 46,
                                  onTap: widget.onDismiss!,
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: _VitraPrimaryButton(
                                  label: widget.event.ctaLabel,
                                  tokens: t,
                                  height: widget.compact ? 42 : 46,
                                  onTap: widget.onReplyTap,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryGlassButton extends StatelessWidget {
  const _SecondaryGlassButton({
    required this.label,
    required this.tokens,
    required this.height,
    required this.onTap,
  });

  final String label;
  final IslandTokens tokens;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: tokens.secondaryCtaBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.secondaryCtaBorder, width: 1),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: tokens.secondaryCtaInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VitraPrimaryButton extends StatelessWidget {
  const _VitraPrimaryButton({
    required this.label,
    required this.tokens,
    required this.height,
    required this.onTap,
  });

  final String label;
  final IslandTokens tokens;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final chipSize = height - 12;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          height: height,
          padding: const EdgeInsets.fromLTRB(18, 0, 6, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tokens.primaryCtaBg, tokens.primaryCtaBgBottom],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: tokens.isDark ? 0.28 : 0.14),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.primaryCtaInk,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Container(
                width: chipSize,
                height: chipSize,
                decoration: BoxDecoration(
                  color: tokens.primaryChipBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 15,
                  color: tokens.primaryChipInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints Vitra's physical glass bevel (top-left bright lip, bottom-right soft lip)
/// plus a razor-sharp 1px pure silver specular perimeter arc (no fuzzy color glow).
class _VitraSilverRimPainter extends CustomPainter {
  _VitraSilverRimPainter({
    required this.radius,
    required this.tokens,
    required this.angle,
    required this.enableShimmer,
  });

  final double radius;
  final IslandTokens tokens;
  final double angle;
  final bool enableShimmer;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(radius));

    // Base hairline border
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = tokens.rimOuter,
    );

    if (!enableShimmer) return;

    // Static top-left -> bottom-right pure silver thickness rim
    final staticRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          tokens.innerBevelTopLeft,
          tokens.rimMid,
          Colors.transparent,
          tokens.rimAccent,
        ],
        stops: const [0.0, 0.28, 0.62, 1.0],
      ).createShader(rect);
    canvas.drawRRect(outer, staticRim);

    // Slow pure-silver specular highlight arc (monochrome — replaces rotating amber/cyan)
    final shimmerRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..shader = SweepGradient(
        transform: GradientRotation(angle),
        colors: [
          Colors.transparent,
          tokens.rimHighlight.withValues(alpha: tokens.isDark ? 0.85 : 0.92),
          Colors.transparent,
          Colors.transparent,
          tokens.rimAccent.withValues(alpha: tokens.isDark ? 0.45 : 0.4),
          Colors.transparent,
        ],
        stops: const [0.0, 0.09, 0.22, 0.52, 0.62, 0.78],
      ).createShader(rect);
    canvas.drawRRect(outer, shimmerRim);
  }

  @override
  bool shouldRepaint(covariant _VitraSilverRimPainter oldDelegate) {
    return oldDelegate.angle != angle ||
        oldDelegate.tokens != tokens ||
        oldDelegate.enableShimmer != enableShimmer ||
        oldDelegate.radius != radius;
  }
}
