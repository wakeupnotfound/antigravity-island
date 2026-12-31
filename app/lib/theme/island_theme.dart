import 'package:material_ui/material_ui.dart';

/// Restrained monochrome glass tokens inspired by:
/// - Material & CTA craft: Vitra Glass Pricing (26px glass slab, inner bevel, fading hairline, solid pill + arrow chip)
/// - Surface & edge: Liquid Glass Notification (pure silver specular rim, zero neon color glow)
/// - Information architecture: Sync Status Toast (header icon + status dot pill + context row + dual footer actions)
class IslandTokens {
  const IslandTokens({
    required this.isDark,
    required this.stageBg,
    required this.railBg,
    required this.panelBg,
    required this.panelBorder,
    required this.inputBg,
    required this.glassTint,
    required this.glassSheenTop,
    required this.glassSheenBottom,
    required this.rimOuter,
    required this.rimHighlight,
    required this.rimMid,
    required this.rimAccent,
    required this.innerBevelTopLeft,
    required this.innerBevelBottomRight,
    required this.dividerStart,
    required this.dividerEnd,
    required this.iconTileBg,
    required this.iconTileBorder,
    required this.iconInk,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.primaryCtaBg,
    required this.primaryCtaBgBottom,
    required this.primaryCtaInk,
    required this.primaryChipBg,
    required this.primaryChipInk,
    required this.secondaryCtaBg,
    required this.secondaryCtaBorder,
    required this.secondaryCtaInk,
    required this.statusPillBg,
    required this.statusPillBorder,
    required this.wallpaperStops,
    required this.wallpaperOrbA,
    required this.wallpaperOrbB,
    required this.dotPending,
    required this.dotCompleted,
    required this.dotError,
    required this.dotCanceled,
    required this.sheetBg,
    required this.optionBg,
    required this.optionSelectedBg,
    required this.cardShadow,
  });

  final bool isDark;
  final Color stageBg;
  final Color railBg;
  final Color panelBg;
  final Color panelBorder;
  final Color inputBg;

  final Color glassTint;
  final Color glassSheenTop;
  final Color glassSheenBottom;
  final Color rimOuter;
  final Color rimHighlight;
  final Color rimMid;
  final Color rimAccent;
  final Color innerBevelTopLeft;
  final Color innerBevelBottomRight;
  final Color dividerStart;
  final Color dividerEnd;

  final Color iconTileBg;
  final Color iconTileBorder;
  final Color iconInk;

  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;

  final Color primaryCtaBg;
  final Color primaryCtaBgBottom;
  final Color primaryCtaInk;
  final Color primaryChipBg;
  final Color primaryChipInk;

  final Color secondaryCtaBg;
  final Color secondaryCtaBorder;
  final Color secondaryCtaInk;

  final Color statusPillBg;
  final Color statusPillBorder;

  final List<Color> wallpaperStops;
  final Color wallpaperOrbA;
  final Color wallpaperOrbB;

  final Color dotPending;
  final Color dotCompleted;
  final Color dotError;
  final Color dotCanceled;

  final Color sheetBg;
  final Color optionBg;
  final Color optionSelectedBg;
  final Color cardShadow;

  /// Pure smoked Vitra dark glass with crisp silver specular rim (no rainbow glow).
  static const IslandTokens dark = IslandTokens(
    isDark: true,
    stageBg: Color(0xFF07080A),
    railBg: Color(0xCC0D0F12),
    panelBg: Color(0xFF131519),
    panelBorder: Color(0x1AFFFFFF),
    inputBg: Color(0xFF0B0C0F),
    glassTint: Color(0x88101216),
    glassSheenTop: Color(0x36FFFFFF),
    glassSheenBottom: Color(0x1CFFFFFF),
    rimOuter: Color(0x38FFFFFF),
    rimHighlight: Color(0xE0FFFFFF),
    rimMid: Color(0x36FFFFFF),
    rimAccent: Color(0x94D4D8DF), // pure brushed silver
    innerBevelTopLeft: Color(0x88FFFFFF),
    innerBevelBottomRight: Color(0x22FFFFFF),
    dividerStart: Color(0x47FFFFFF),
    dividerEnd: Color(0x14FFFFFF),
    iconTileBg: Color(0x18FFFFFF),
    iconTileBorder: Color(0x24FFFFFF),
    iconInk: Color(0xFFF6F5F2),
    inkPrimary: Color(0xFFF6F5F2), // Vitra warm cream white
    inkSecondary: Color(0xFFD0CFCB),
    inkMuted: Color(0xFFA0A0A4),
    primaryCtaBg: Color(0xFFFFFFFF),
    primaryCtaBgBottom: Color(0xFFE5E3DD), // Vitra solid warm-cream CTA
    primaryCtaInk: Color(0xFF0D0D0D),
    primaryChipBg: Color(0xFF0D0D0D),
    primaryChipInk: Color(0xFFF6F5F2),
    secondaryCtaBg: Color(0x80090A0D),
    secondaryCtaBorder: Color(0x36FFFFFF),
    secondaryCtaInk: Color(0xFFF0EFEA),
    statusPillBg: Color(0x16FFFFFF),
    statusPillBorder: Color(0x28FFFFFF),
    // Calm architectural slate-stone dusk backdrop (zero flashy saturation)
    wallpaperStops: [
      Color(0xFF1B1F24),
      Color(0xFF2B3138),
      Color(0xFF3E454D),
      Color(0xFF1C2026),
    ],
    wallpaperOrbA: Color(0x30C5CDD6),
    wallpaperOrbB: Color(0x2612151A),
    // Single restrained 6px status indicator dots
    dotPending: Color(0xFFD4A359), // muted champagne brass
    dotCompleted: Color(0xFF52B8A6), // calm sage teal
    dotError: Color(0xFFD9726C), // muted terracotta coral
    dotCanceled: Color(0xFF8C929C), // cool zinc
    sheetBg: Color(0xEC111317),
    optionBg: Color(0xFF191C22),
    optionSelectedBg: Color(0x1FFFFFFF),
    cardShadow: Color(0xB8000000),
  );

  /// Clear pearl Vitra light glass with crisp silver-zinc hairline & obsidian CTA.
  static const IslandTokens light = IslandTokens(
    isDark: false,
    stageBg: Color(0xFFECEFF3),
    railBg: Color(0xE8F5F7FA),
    panelBg: Color(0xFFFFFFFF),
    panelBorder: Color(0x140D0D0D),
    inputBg: Color(0xFFF4F6F8),
    glassTint: Color(0xAEFFFFFF),
    glassSheenTop: Color(0xAAFFFFFF),
    glassSheenBottom: Color(0x47FFFFFF),
    rimOuter: Color(0x260D0D0D),
    rimHighlight: Color(0xFFFFFFFF),
    rimMid: Color(0x3894A3B8),
    rimAccent: Color(0x7064748B), // cool brushed silver edge
    innerBevelTopLeft: Color(0xE6FFFFFF),
    innerBevelBottomRight: Color(0x3894A3B8),
    dividerStart: Color(0x290D0D0D),
    dividerEnd: Color(0x0A0D0D0D),
    iconTileBg: Color(0xFF141619),
    iconTileBorder: Color(0x140D0D0D),
    iconInk: Color(0xFFF6F5F2),
    inkPrimary: Color(0xFF0E1014),
    inkSecondary: Color(0xFF3F444D),
    inkMuted: Color(0xFF6B7280),
    primaryCtaBg: Color(0xFF181A1F),
    primaryCtaBgBottom: Color(0xFF0C0D10), // inverted solid obsidian Vitra CTA
    primaryCtaInk: Color(0xFFF6F5F2),
    primaryChipBg: Color(0xFFF6F5F2),
    primaryChipInk: Color(0xFF0E1014),
    secondaryCtaBg: Color(0x88FFFFFF),
    secondaryCtaBorder: Color(0x1F0D0D0D),
    secondaryCtaInk: Color(0xFF181A1F),
    statusPillBg: Color(0xA8FFFFFF),
    statusPillBorder: Color(0x1F0D0D0D),
    // Serene alabaster-stone daylight backdrop for glass refraction
    wallpaperStops: [
      Color(0xFFC6CED6),
      Color(0xFFDCE2E8),
      Color(0xFFEBEFF3),
      Color(0xFFBFC8D2),
    ],
    wallpaperOrbA: Color(0x7AFFFFFF),
    wallpaperOrbB: Color(0x3882909E),
    dotPending: Color(0xFFB4802E),
    dotCompleted: Color(0xFF1D8C7B),
    dotError: Color(0xFFC24F48),
    dotCanceled: Color(0xFF6B7280),
    sheetBg: Color(0xF2F7F8FA),
    optionBg: Color(0xFFFFFFFF),
    optionSelectedBg: Color(0x0F0D0D0D),
    cardShadow: Color(0x2B0F172A),
  );

  static IslandTokens of(bool isDark) => isDark ? dark : light;
}

class IslandTheme {
  IslandTheme._();

  static const List<String> cjkFontFallback = [
    'PingFang SC',
    'Hiragino Sans GB',
    'Noto Sans SC',
    'Microsoft YaHei',
    'sans-serif',
  ];

  static const List<String> monoFontFallback = [
    'SF Mono',
    'JetBrains Mono',
    'Menlo',
    'monospace',
  ];

  static ThemeData build(bool isDark) {
    final t = IslandTokens.of(isDark);
    final base = ThemeData(
      brightness: isDark ? Brightness.dark : Brightness.light,
      useMaterial3: true,
      colorScheme: (isDark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
        primary: t.inkPrimary,
        secondary: t.inkSecondary,
        surface: t.panelBg,
        error: t.dotError,
        onPrimary: t.primaryCtaInk,
        onSurface: t.inkPrimary,
      ),
      scaffoldBackgroundColor: t.stageBg,
      fontFamilyFallback: cjkFontFallback,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: t.inkPrimary,
        displayColor: t.inkPrimary,
        fontFamilyFallback: cjkFontFallback,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.inputBg,
        labelStyle: TextStyle(color: t.inkMuted, fontSize: 13),
        hintStyle: TextStyle(color: t.inkMuted.withValues(alpha: 0.7), fontSize: 12.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.panelBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.panelBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.inkSecondary, width: 1.2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}
