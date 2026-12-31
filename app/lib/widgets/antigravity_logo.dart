import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';

/// Sculpted Antigravity arch mark supporting `Full color`, `Zenith`, and `Graphite`
/// variants on both light (white squircle) and dark (obsidian squircle) tiles.
class AntigravityLogoTile extends StatelessWidget {
  const AntigravityLogoTile({
    super.key,
    required this.style,
    required this.isDark,
    this.size = 36,
    this.radius,
  });

  final AntigravityLogoStyle style;
  final bool isDark;
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final corner = radius ?? size * 0.27;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF060709) : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(corner),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.black.withValues(alpha: 0.08),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.07),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.05),
          ),
        ],
      ),
      child: Center(
        child: AntigravityLogoMark(
          style: style,
          isDark: isDark,
          size: size * 0.72,
        ),
      ),
    );
  }
}

/// Standalone Antigravity arch glyph without the enclosing squircle tile
/// (used inside the compact Dynamic Island pill).
class AntigravityLogoMark extends StatelessWidget {
  const AntigravityLogoMark({
    super.key,
    required this.style,
    required this.isDark,
    this.size = 20,
  });

  final AntigravityLogoStyle style;
  final bool isDark;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AntigravityArchPainter(style: style, isDark: isDark),
      ),
    );
  }
}

class _AntigravityArchPainter extends CustomPainter {
  _AntigravityArchPainter({
    required this.style,
    required this.isDark,
  });

  final AntigravityLogoStyle style;
  final bool isDark;

  /// Smooth wishbone arch contour calibrated to the Antigravity app icon silhouette.
  Path _buildArchPath(Size size) {
    final w = size.width;
    final h = size.height;

    return Path()
      // Top crown peak
      ..moveTo(w * 0.50, h * 0.11)
      // Right shoulder -> sweeping outer right leg -> rounded tip
      ..cubicTo(w * 0.62, h * 0.11, w * 0.69, h * 0.34, w * 0.76, h * 0.58)
      ..cubicTo(w * 0.80, h * 0.70, w * 0.88, h * 0.78, w * 0.86, h * 0.84)
      ..cubicTo(w * 0.83, h * 0.90, w * 0.74, h * 0.86, w * 0.69, h * 0.78)
      // Inner right leg sweeping up into smooth bell cavity
      ..cubicTo(w * 0.63, h * 0.69, w * 0.59, h * 0.59, w * 0.50, h * 0.59)
      // Inner left leg sweeping down to left tip
      ..cubicTo(w * 0.41, h * 0.59, w * 0.37, h * 0.69, w * 0.31, h * 0.78)
      ..cubicTo(w * 0.26, h * 0.86, w * 0.17, h * 0.90, w * 0.14, h * 0.84)
      ..cubicTo(w * 0.12, h * 0.78, w * 0.20, h * 0.70, w * 0.24, h * 0.58)
      // Sweeping outer left leg -> back up to crown
      ..cubicTo(w * 0.31, h * 0.34, w * 0.38, h * 0.11, w * 0.50, h * 0.11)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arch = _buildArchPath(size);

    // Subtle backing glow on dark tiles so the icon breathes naturally like the app selector
    if (isDark && style != AntigravityLogoStyle.graphite) {
      final glowColor = style == AntigravityLogoStyle.fullColor
          ? const Color(0x553B82F6)
          : const Color(0x664DA3FF);
      canvas.drawPath(
        arch,
        Paint()
          ..color = glowColor
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.12),
      );
    }

    switch (style) {
      case AntigravityLogoStyle.fullColor:
        // Base cobalt-blue to cyan gradient along the arch body
        canvas.drawPath(
          arch,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF4FB3FF),
                Color(0xFF28A4EB),
                Color(0xFF3976FF),
              ],
              stops: [0.0, 0.52, 1.0],
            ).createShader(rect),
        );
        // Save clip to paint soft multi-hue prism crest inside the arch
        canvas.save();
        canvas.clipPath(arch);
        // Warm red-amber-green spectrum at upper-left crest
        canvas.drawCircle(
          Offset(size.width * 0.44, size.height * 0.24),
          size.width * 0.26,
          Paint()
            ..shader = const RadialGradient(
              colors: [
                Color(0xFFF5B727),
                Color(0xFFEE6C4D),
                Color(0x00EE6C4D),
              ],
              stops: [0.0, 0.52, 1.0],
            ).createShader(rect),
        );
        // Emerald-teal blend down the left flank
        canvas.drawCircle(
          Offset(size.width * 0.30, size.height * 0.48),
          size.width * 0.30,
          Paint()
            ..shader = const RadialGradient(
              colors: [
                Color(0xFF4CD37B),
                Color(0xAA2BC3D6),
                Color(0x002BC3D6),
              ],
              stops: [0.0, 0.48, 1.0],
            ).createShader(rect),
        );
        // Crisp bright blue specular crest highlight
        canvas.drawCircle(
          Offset(size.width * 0.50, size.height * 0.14),
          size.width * 0.18,
          Paint()
            ..shader = const RadialGradient(
              colors: [
                Color(0xAAFFFFFF),
                Color(0x00FFFFFF),
              ],
            ).createShader(rect),
        );
        canvas.restore();
        break;

      case AntigravityLogoStyle.zenith:
        canvas.drawPath(
          arch,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFEAF4FF),
                Color(0xFF7CB8FF),
                Color(0xFF3378FF),
              ],
              stops: [0.0, 0.38, 1.0],
            ).createShader(rect),
        );
        canvas.save();
        canvas.clipPath(arch);
        // Deep sculpted inner cavity shadow
        canvas.drawCircle(
          Offset(size.width * 0.50, size.height * 0.66),
          size.width * 0.28,
          Paint()
            ..shader = const RadialGradient(
              colors: [
                Color(0x881D4ED8),
                Color(0x001D4ED8),
              ],
            ).createShader(rect),
        );
        canvas.restore();
        break;

      case AntigravityLogoStyle.graphite:
        canvas.drawPath(
          arch,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? const [
                      Color(0xFFF3F4F6),
                      Color(0xFFAEB4BE),
                      Color(0xFF5A616C),
                    ]
                  : const [
                      Color(0xFFD1D5DB),
                      Color(0xFF8B929E),
                      Color(0xFF474C56),
                    ],
              stops: const [0.0, 0.42, 1.0],
            ).createShader(rect),
        );
        canvas.save();
        canvas.clipPath(arch);
        canvas.drawCircle(
          Offset(size.width * 0.48, size.height * 0.16),
          size.width * 0.22,
          Paint()
            ..shader = const RadialGradient(
              colors: [
                Color(0xCCFFFFFF),
                Color(0x00FFFFFF),
              ],
            ).createShader(rect),
        );
        canvas.restore();
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _AntigravityArchPainter oldDelegate) {
    return oldDelegate.style != style || oldDelegate.isDark != isDark;
  }
}
