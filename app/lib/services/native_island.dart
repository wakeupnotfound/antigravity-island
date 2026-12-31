import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/island_event.dart';

/// Platform bridge to native iOS ActivityKit (Dynamic Island) and
/// Android WindowManager glowing floating overlay + Live Updates notification.
///
/// Gracefully becomes a no-op on Flutter Web preview.
class NativeIslandBridge {
  NativeIslandBridge._();

  static const MethodChannel _channel = MethodChannel('com.juheng.antigravity_island/native');

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static Future<Map<String, dynamic>> getCapabilities() async {
    if (!isSupported) {
      return {
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'supportsDynamicIsland': false,
        'supportsFloatingOverlay': false,
        'overlayGranted': false,
        'liveActivitiesEnabled': false,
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
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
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
