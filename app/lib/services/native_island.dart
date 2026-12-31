import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/island_event.dart';

/// Platform bridge to native iOS ActivityKit (Dynamic Island) and
/// Android cutout-aware floating overlay, HyperOS shortcuts, persistent settings,
/// and background WebSocket foreground service.
class NativeIslandBridge {
  NativeIslandBridge._();

  static const MethodChannel _channel = MethodChannel('com.juheng.antigravity_island/native');
  static bool _handlerRegistered = false;

  static void Function(String eventId, String conversationId)? onReplyDeepLink;
  static void Function(String eventId)? onOverlayDismissed;

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void ensureCallbackHandler() {
    if (!isSupported || _handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      final args = call.arguments is Map ? Map<String, dynamic>.from(call.arguments as Map) : {};
      if (call.method == 'onReplyDeepLink') {
        onReplyDeepLink?.call(
          args['eventId']?.toString() ?? '',
          args['conversationId']?.toString() ?? '',
        );
      } else if (call.method == 'onOverlayDismissed') {
        onOverlayDismissed?.call(args['eventId']?.toString() ?? '');
      }
    });
  }

  static Future<Map<String, dynamic>> getCapabilities() async {
    if (!isSupported) {
      return {
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'supportsDynamicIsland': false,
        'supportsFloatingOverlay': false,
        'overlayGranted': false,
        'liveActivitiesEnabled': false,
        'isXiaomiHyperOS': false,
      };
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getCapabilities');
      return result ?? {};
    } on MissingPluginException {
      return {'error': 'native_channel_not_linked'};
    } on PlatformException {
      return {'error': 'platform_error'};
    }
  }

  static Future<Map<String, dynamic>> loadSettings() async {
    if (!isAndroid) return {};
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('loadSettings');
      return result ?? {};
    } on MissingPluginException {
      return {};
    } on PlatformException {
      return {};
    }
  }

  static Future<void> saveSettings(Map<String, dynamic> values) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('saveSettings', values);
    } on MissingPluginException {
      // Ignored during UI-only tests or non-linked embeds.
    } on PlatformException {
      // Ignored if native preferences write fails transiently.
    }
  }

  static Future<void> startBackgroundService({
    required String wsUrl,
    required String token,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('startBackgroundService', {
        'wsUrl': wsUrl,
        'token': token,
      });
    } on MissingPluginException {
      // Ignored during UI-only tests.
    } on PlatformException {
      // Foreground service start can be denied under strict OEM rules.
    }
  }

  static Future<void> stopBackgroundService() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stopBackgroundService');
    } on MissingPluginException {
      // Ignored during UI-only tests.
    } on PlatformException {
      // Safe fallback if service was already stopped.
    }
  }

  static Future<bool> openHyperOsPermissions() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('openHyperOsPermissions') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> previewOnHome(
    IslandEvent event, {
    required bool isDark,
    required String logoStyle,
    required bool startExpanded,
  }) async {
    if (!isAndroid) return false;
    try {
      final payload = event.toNativePayload()
        ..['isDark'] = isDark
        ..['logoStyle'] = logoStyle
        ..['startExpanded'] = startExpanded;
      return await _channel.invokeMethod<bool>('previewOnHome', payload) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> showEvent(
    IslandEvent event, {
    bool isDark = true,
    String logoStyle = 'fullColor',
  }) async {
    if (!isSupported) return;
    try {
      final payload = event.toNativePayload()
        ..['isDark'] = isDark
        ..['logoStyle'] = logoStyle;
      await _channel.invokeMethod<void>('showEvent', payload);
    } on MissingPluginException {
      // Safe fallback during UI-only tests.
    }
  }

  static Future<void> dismiss({String? eventId}) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('dismiss', {'eventId': eventId});
    } on MissingPluginException {
      // Safe fallback during UI-only tests.
    }
  }

  static Future<bool> requestOverlayPermission() async {
    if (!isAndroid) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestOverlayPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> requestNotificationPermission() async {
    if (!isSupported) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestNotificationPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<String?> getPushToken() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('getPushToken');
    } on MissingPluginException {
      return null;
    }
  }
}
