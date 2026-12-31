import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/island_event.dart';
import 'native_island.dart';

enum BridgeConnectionStatus {
  demo,
  connecting,
  connected,
  error,
}

/// Manages real-time LAN / Tailscale WebSocket sync with the Antigravity Island Bridge,
/// persists connection config on Android, and keeps a native foreground listener active.
class BridgeController extends ChangeNotifier {
  BridgeController() {
    final initial = IslandEvent.preset('ask2');
    _snapshot = IslandStateSnapshot(
      activeEvent: initial,
      pending: [initial],
      totalPendingQuestions: initial.questionCount,
      history: [
        initial,
        IslandEvent.preset('done'),
      ],
      deviceCount: 1,
    );
  }

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  bool _manualDisconnect = false;

  BridgeConnectionStatus _status = BridgeConnectionStatus.demo;
  String _wsUrl = 'ws://192.168.31.250:19527/ws';
  String _token = '';
  String _statusMessage = '本地演示模式（填入电脑 Bridge 地址即可实时同步）';
  IslandStateSnapshot _snapshot = IslandStateSnapshot.empty;
  bool _isDark = true;
  String _logoStyle = 'fullColor';

  BridgeConnectionStatus get status => _status;
  String get wsUrl => _wsUrl;
  String get token => _token;
  String get statusMessage => _statusMessage;
  IslandStateSnapshot get snapshot => _snapshot;
  IslandEvent? get activeEvent => _snapshot.activeEvent;

  Future<Map<String, dynamic>> hydrateSavedSettings() async {
    final saved = await NativeIslandBridge.loadSettings();
    final savedUrl = saved['wsUrl']?.toString().trim() ?? '';
    final savedToken = saved['token']?.toString().trim() ?? '';
    if (savedUrl.isNotEmpty) _wsUrl = savedUrl;
    if (savedToken.isNotEmpty) _token = savedToken;
    notifyListeners();

    if (savedUrl.isNotEmpty && savedToken.isNotEmpty) {
      unawaited(connect(wsUrl: savedUrl, token: savedToken));
    }
    return saved;
  }

  void updateAppearance({required bool isDark, required String logoStyle}) {
    _isDark = isDark;
    _logoStyle = logoStyle;
    NativeIslandBridge.saveSettings({
      'isDark': isDark,
      'logoStyle': logoStyle,
    });
  }

  /// Splits pasted pairing links like `ws://192.168.31.250:19527/ws?token=abc` automatically.
  (String url, String token) parsePairingInput(String rawUrl, String rawToken) {
    final trimmedUrl = rawUrl.trim();
    var token = rawToken.trim();
    try {
      final parsed = Uri.parse(trimmedUrl);
      final embeddedToken = parsed.queryParameters['token']?.trim() ?? '';
      if (embeddedToken.isNotEmpty) {
        token = embeddedToken;
        final cleanedParams = Map<String, String>.from(parsed.queryParameters)
          ..remove('token');
        final cleanUri = Uri(
          scheme: parsed.scheme,
          userInfo: parsed.userInfo,
          host: parsed.host,
          port: parsed.hasPort ? parsed.port : null,
          path: parsed.path,
          queryParameters: cleanedParams.isEmpty ? null : cleanedParams,
        );
        return (cleanUri.toString(), token);
      }
    } catch (_) {
      // Handled by connect validation below.
    }
    return (trimmedUrl, token);
  }

  Future<void> connect({required String wsUrl, required String token}) async {
    final (cleanUrl, cleanToken) = parsePairingInput(wsUrl, token);
    _manualDisconnect = false;
    _wsUrl = cleanUrl;
    _token = cleanToken;
    _reconnectTimer?.cancel();
    await _closeSocket();

    if (_wsUrl.isEmpty) {
      _status = BridgeConnectionStatus.error;
      _statusMessage = '请输入有效的 WebSocket 地址';
      notifyListeners();
      return;
    }

    Uri uri;
    try {
      final parsed = Uri.parse(_wsUrl);
      final params = Map<String, String>.from(parsed.queryParameters);
      if (_token.isNotEmpty) params['token'] = _token;
      uri = parsed.replace(queryParameters: params);
    } catch (_) {
      _status = BridgeConnectionStatus.error;
      _statusMessage = 'WebSocket 地址格式无效';
      notifyListeners();
      return;
    }

    await NativeIslandBridge.saveSettings({
      'wsUrl': _wsUrl,
      'token': _token,
      'isDark': _isDark,
      'logoStyle': _logoStyle,
    });
    // Start native background WS listener on Android so events still arrive off-app.
    unawaited(NativeIslandBridge.startBackgroundService(wsUrl: _wsUrl, token: _token));

    _status = BridgeConnectionStatus.connecting;
    _statusMessage = '正在连接 $_wsUrl …';
    notifyListeners();

    try {
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;
      await channel.ready;

      _status = BridgeConnectionStatus.connected;
      _statusMessage = '已实时连接 Bridge（后台保活已开启）';
      notifyListeners();

      _registerDeviceIfSupported();
      _startPing();

      _subscription = channel.stream.listen(
        _handleMessage,
        onError: (Object err) {
          _status = BridgeConnectionStatus.error;
          _statusMessage = '连接出错：$err';
          notifyListeners();
          _scheduleReconnect();
        },
        onDone: () {
          if (_manualDisconnect) return;
          _status = BridgeConnectionStatus.error;
          _statusMessage = '连接已断开，正在重连…';
          notifyListeners();
          _scheduleReconnect();
        },
        cancelOnError: false,
      );
    } catch (_) {
      _status = BridgeConnectionStatus.error;
      _statusMessage = '无法连接 Bridge（检查同一 Wi-Fi、地址与 Token）';
      notifyListeners();
      _scheduleReconnect();
    }
  }

  Future<void> disconnectToDemo() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    await _closeSocket();
    await NativeIslandBridge.stopBackgroundService();
    _status = BridgeConnectionStatus.demo;
    _statusMessage = '已切换至本地演示模式';
    notifyListeners();
  }

  void triggerPreset(String preset) {
    if (_status == BridgeConnectionStatus.connected && _channel != null) {
      if (preset == 'dismiss') {
        _channel!.sink.add(jsonEncode({'type': 'dismiss'}));
      } else {
        _channel!.sink.add(jsonEncode({'type': 'simulate', 'preset': preset}));
      }
      return;
    }

    if (preset == 'dismiss' || preset == 'resolved') {
      _snapshot = IslandStateSnapshot(
        activeEvent: null,
        pending: const [],
        totalPendingQuestions: 0,
        history: _snapshot.history,
        deviceCount: _snapshot.deviceCount,
      );
      NativeIslandBridge.dismiss();
      notifyListeners();
      return;
    }

    final event = IslandEvent.preset(preset);
    final isDemoStop = event.kind != IslandEventKind.pending;
    final nextPending = event.kind == IslandEventKind.pending
        ? [event, ..._snapshot.pending.where((e) => e.id != event.id)]
        : _snapshot.pending
            .where((e) => e.conversationId != event.conversationId)
            .toList();
    final total = nextPending.fold<int>(0, (sum, e) => sum + e.questionCount);
    final nextHistory = [event, ..._snapshot.history].take(20).toList();

    _snapshot = IslandStateSnapshot(
      activeEvent: isDemoStop
          ? event
          : (nextPending.isNotEmpty ? nextPending.first : event),
      pending: nextPending,
      totalPendingQuestions: total,
      history: nextHistory,
      deviceCount: _snapshot.deviceCount,
    );
    notifyListeners();
  }

  void dismissActive({String? eventId}) {
    final targetId = eventId ?? _snapshot.activeEvent?.id;
    if (targetId == null || targetId.isEmpty) return;

    if (_status == BridgeConnectionStatus.connected && _channel != null) {
      _channel!.sink.add(jsonEncode({'type': 'dismiss', 'eventId': targetId}));
      return;
    }

    final remaining = _snapshot.pending.where((e) => e.id != targetId).toList();
    final total = remaining.fold<int>(0, (sum, e) => sum + e.questionCount);
    _snapshot = IslandStateSnapshot(
      activeEvent: remaining.isNotEmpty ? remaining.first : null,
      pending: remaining,
      totalPendingQuestions: total,
      history: _snapshot.history,
      deviceCount: _snapshot.deviceCount,
    );
    NativeIslandBridge.dismiss(eventId: targetId);
    notifyListeners();
  }

  IslandEvent? findEventById(String eventId) {
    if (eventId.isEmpty) return _snapshot.activeEvent;
    for (final item in _snapshot.pending) {
      if (item.id == eventId) return item;
    }
    for (final item in _snapshot.history) {
      if (item.id == eventId) return item;
    }
    return _snapshot.activeEvent;
  }

  Future<bool> probeHealth(String wsUrl) async {
    try {
      final (cleanUrl, _) = parsePairingInput(wsUrl, '');
      final parsed = Uri.parse(cleanUrl);
      final scheme = parsed.scheme == 'wss' ? 'https' : 'http';
      final healthUri = parsed.replace(
        scheme: scheme,
        path: '/api/health',
        queryParameters: const {},
      );
      final res = await http.get(healthUri).timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  void _handleMessage(dynamic raw) {
    if (raw is! String) return;
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    final type = msg['type']?.toString();
    if (type == 'welcome' || type == 'state' || type == 'event') {
      final stateRaw = msg['state'];
      if (stateRaw is Map) {
        _snapshot = IslandStateSnapshot.fromJson(Map<String, dynamic>.from(stateRaw));
        final active = _snapshot.activeEvent;
        if (active == null) {
          NativeIslandBridge.dismiss();
        } else if (type == 'event') {
          NativeIslandBridge.showEvent(active, isDark: _isDark, logoStyle: _logoStyle);
        }
        notifyListeners();
      }
    }
  }

  Future<void> _registerDeviceIfSupported() async {
    if (_channel == null) return;
    final token = await NativeIslandBridge.getPushToken();
    final platform = kIsWeb
        ? 'web'
        : defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android';
    _channel?.sink.add(
      jsonEncode({
        'type': 'register_device',
        'device': {
          'id': '$platform-${kIsWeb ? "preview" : "client"}',
          'platform': platform,
          'name': kIsWeb ? 'Chrome 实时预览' : 'Antigravity Island ($platform)',
          'pushToken': token ?? '',
          'liveActivityToken': platform == 'ios' ? (token ?? '') : '',
        },
      }),
    );
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_status == BridgeConnectionStatus.connected && _channel != null) {
        _channel!.sink.add(jsonEncode({'type': 'ping'}));
      }
    });
  }

  void _scheduleReconnect() {
    if (_manualDisconnect) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 4), () {
      if (!_manualDisconnect) {
        connect(wsUrl: _wsUrl, token: _token);
      }
    });
  }

  Future<void> _closeSocket() async {
    _pingTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }

  @override
  void dispose() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    super.dispose();
  }
}
