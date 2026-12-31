import 'package:material_ui/material_ui.dart';

/// Mirrors the Color scheme control in the Antigravity mobile app's Appearance screen.
enum IslandColorScheme {
  system('System', '跟随系统'),
  light('Light', '浅色'),
  dark('Dark', '深色');

  const IslandColorScheme(this.label, this.cnLabel);
  final String label;
  final String cnLabel;

  bool resolveIsDark(Brightness platformBrightness) {
    switch (this) {
      case IslandColorScheme.system:
        return platformBrightness == Brightness.dark;
      case IslandColorScheme.light:
        return false;
      case IslandColorScheme.dark:
        return true;
    }
  }
}

/// Mirrors the Logo variants shown in the Antigravity mobile app's Appearance screen.
enum AntigravityLogoStyle {
  fullColor('Full color'),
  zenith('Zenith'),
  graphite('Graphite');

  const AntigravityLogoStyle(this.label);
  final String label;
}
