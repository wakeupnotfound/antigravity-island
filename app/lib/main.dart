import 'package:material_ui/material_ui.dart';

import 'models/appearance_settings.dart';
import 'screens/home_screen.dart';
import 'services/bridge_client.dart';
import 'services/native_island.dart';
import 'theme/island_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AntigravityIslandApp());
}

class AntigravityIslandApp extends StatefulWidget {
  const AntigravityIslandApp({super.key});

  @override
  State<AntigravityIslandApp> createState() => _AntigravityIslandAppState();
}

class _AntigravityIslandAppState extends State<AntigravityIslandApp>
    with WidgetsBindingObserver {
  late final BridgeController _controller;
  IslandColorScheme _colorScheme = IslandColorScheme.system;
  AntigravityLogoStyle _logoStyle = AntigravityLogoStyle.fullColor;
  Brightness _platformBrightness = Brightness.dark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _platformBrightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    _controller = BridgeController();
    NativeIslandBridge.ensureCallbackHandler();
    NativeIslandBridge.onOverlayDismissed = (eventId) {
      _controller.dismissActive(eventId: eventId.isEmpty ? null : eventId);
    };
    _hydrateState();
  }

  Future<void> _hydrateState() async {
    final saved = await _controller.hydrateSavedSettings();
    if (!mounted || saved.isEmpty) {
      _syncNativeAppearance();
      return;
    }
    final schemeName = saved['colorScheme']?.toString();
    final logoName = saved['logoStyle']?.toString();
    setState(() {
      if (schemeName != null) {
        _colorScheme = IslandColorScheme.values.firstWhere(
          (v) => v.name == schemeName,
          orElse: () => _colorScheme,
        );
      }
      if (logoName != null) {
        _logoStyle = AntigravityLogoStyle.values.firstWhere(
          (v) => v.name == logoName,
          orElse: () => _logoStyle,
        );
      }
    });
    _syncNativeAppearance();
  }

  @override
  void didChangePlatformBrightness() {
    final next = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    if (next == _platformBrightness) return;
    setState(() => _platformBrightness = next);
    _syncNativeAppearance();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  bool get _resolvedIsDark => _colorScheme.resolveIsDark(_platformBrightness);

  void _syncNativeAppearance() {
    _controller.updateAppearance(
      isDark: _resolvedIsDark,
      logoStyle: _logoStyle.name,
    );
  }

  void _setColorScheme(IslandColorScheme scheme) {
    setState(() => _colorScheme = scheme);
    NativeIslandBridge.saveSettings({'colorScheme': scheme.name});
    _syncNativeAppearance();
  }

  void _setLogoStyle(AntigravityLogoStyle style) {
    setState(() => _logoStyle = style);
    NativeIslandBridge.saveSettings({'logoStyle': style.name});
    _syncNativeAppearance();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _resolvedIsDark;
    return MaterialApp(
      title: 'Antigravity Island',
      debugShowCheckedModeBanner: false,
      theme: IslandTheme.build(false),
      darkTheme: IslandTheme.build(true),
      themeMode: switch (_colorScheme) {
        IslandColorScheme.system => ThemeMode.system,
        IslandColorScheme.light => ThemeMode.light,
        IslandColorScheme.dark => ThemeMode.dark,
      },
      home: HomeScreen(
        controller: _controller,
        colorScheme: _colorScheme,
        logoStyle: _logoStyle,
        isDark: isDark,
        onColorSchemeChanged: _setColorScheme,
        onLogoStyleChanged: _setLogoStyle,
      ),
    );
  }
}
