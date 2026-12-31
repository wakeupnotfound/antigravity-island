import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';
import '../models/island_event.dart';
import '../services/bridge_client.dart';
import '../services/native_island.dart';
import '../theme/island_theme.dart';
import '../widgets/amber_diamond_badge.dart';
import '../widgets/appearance_panel.dart';
import '../widgets/dynamic_island_pill.dart';
import '../widgets/glowing_notification_card.dart';
import '../widgets/phone_stage_preview.dart';
import '../widgets/question_reply_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.colorScheme,
    required this.logoStyle,
    required this.isDark,
    required this.onColorSchemeChanged,
    required this.onLogoStyleChanged,
  });

  final BridgeController controller;
  final IslandColorScheme colorScheme;
  final AntigravityLogoStyle logoStyle;
  final bool isDark;
  final ValueChanged<IslandColorScheme> onColorSchemeChanged;
  final ValueChanged<AntigravityLogoStyle> onLogoStyleChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PreviewSurfaceMode _previewMode = PreviewSurfaceMode.androidOverlay;
  late final TextEditingController _urlController;
  late final TextEditingController _tokenController;
  bool _islandExpanded = false;
  bool _obscureToken = true;
  bool _isXiaomiHyperOS = false;
  String _deviceModel = '';
  double _pillTopOffsetDp = 0;
  double _cutoutGapDp = 0; // 0 = auto-measured from DisplayCutout.boundingRects
  double _cardTopMarginDp = 6;

  IslandTokens get _tokens => IslandTokens.of(widget.isDark);

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.controller.wsUrl);
    _tokenController = TextEditingController(text: widget.controller.token);
    widget.controller.addListener(_syncControllersFromBridge);
    NativeIslandBridge.onReplyDeepLink = _handleReplyDeepLink;
    _loadDeviceInfo();
  }

  void _syncControllersFromBridge() {
    if (_urlController.text.isEmpty && widget.controller.wsUrl.isNotEmpty) {
      _urlController.text = widget.controller.wsUrl;
    }
    if (_tokenController.text.isEmpty && widget.controller.token.isNotEmpty) {
      _tokenController.text = widget.controller.token;
    }
  }

  Future<void> _loadDeviceInfo() async {
    final caps = await NativeIslandBridge.getCapabilities();
    final saved = await NativeIslandBridge.loadSettings();
    if (!mounted) return;
    setState(() {
      _isXiaomiHyperOS = caps['isXiaomiHyperOS'] == true;
      _deviceModel = caps['model']?.toString() ?? '';
      if (saved['pillTopOffsetDp'] is num) {
        _pillTopOffsetDp = (saved['pillTopOffsetDp'] as num).toDouble();
      }
      if (saved['cutoutGapDp'] is num) {
        _cutoutGapDp = (saved['cutoutGapDp'] as num).toDouble();
      }
      if (saved['cardTopMarginDp'] is num) {
        _cardTopMarginDp = (saved['cardTopMarginDp'] as num).toDouble();
      }
      final savedUrl = saved['wsUrl']?.toString() ?? '';
      final savedToken = saved['token']?.toString() ?? '';
      if (savedUrl.isNotEmpty) _urlController.text = savedUrl;
      if (savedToken.isNotEmpty) _tokenController.text = savedToken;
    });
  }

  void _handleReplyDeepLink(String eventId, String conversationId) {
    if (!mounted) return;
    final target = widget.controller.findEventById(eventId);
    if (target != null) {
      _openReplySheet(target);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncControllersFromBridge);
    if (NativeIslandBridge.onReplyDeepLink == _handleReplyDeepLink) {
      NativeIslandBridge.onReplyDeepLink = null;
    }
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _openReplySheet(IslandEvent event) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: widget.isDark ? 0.62 : 0.34),
      constraints: const BoxConstraints(maxWidth: 520),
      backgroundColor: Colors.transparent,
      builder: (_) => QuestionReplySheet(
        event: event,
        tokens: _tokens,
        logoStyle: widget.logoStyle,
        onDismiss: () => widget.controller.dismissActive(),
      ),
    );
  }

  void _cycleScheme() {
    final next = switch (widget.colorScheme) {
      IslandColorScheme.system => IslandColorScheme.light,
      IslandColorScheme.light => IslandColorScheme.dark,
      IslandColorScheme.dark => IslandColorScheme.system,
    };
    widget.onColorSchemeChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        if (width >= 960) {
          return _buildDesktopStudio(context);
        }
        return _buildMobileCompanion(context);
      },
    );
  }

  Widget _buildDesktopStudio(BuildContext context) {
    final t = _tokens;
    final active = widget.controller.activeEvent;

    return Scaffold(
      backgroundColor: t.stageBg,
      body: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AntigravityIconTile(
                          kind: active?.kind ?? IslandEventKind.pending,
                          tokens: t,
                          logoStyle: widget.logoStyle,
                          size: 32,
                          radius: 9,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Antigravity Island',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.3,
                            color: t.inkPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _StatusBadge(status: widget.controller.status, tokens: t),
                        const SizedBox(width: 12),
                        _CompactSchemePill(
                          colorScheme: widget.colorScheme,
                          tokens: t,
                          onChanged: widget.onColorSchemeChanged,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Vitra 银光玻璃材质 · Antigravity 官方弧形图标（深浅色自适应）',
                      style: TextStyle(fontSize: 12.5, color: t.inkMuted),
                    ),
                    const SizedBox(height: 22),
                    PhoneStagePreview(
                      event: active,
                      mode: _previewMode,
                      tokens: t,
                      logoStyle: widget.logoStyle,
                      onModeChanged: (mode) => setState(() => _previewMode = mode),
                      onReplyTap: () {
                        if (active != null) _openReplySheet(active);
                      },
                      onDismiss: () => widget.controller.dismissActive(),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: 396,
              height: double.infinity,
              decoration: BoxDecoration(
                color: t.railBg,
                border: Border(left: BorderSide(color: t.panelBorder)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAppearanceSection(),
                    const SizedBox(height: 18),
                    _buildSimulatorSection(),
                    const SizedBox(height: 18),
                    _buildConnectionSection(),
                    const SizedBox(height: 18),
                    _buildHistorySection(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileCompanion(BuildContext context) {
    final t = _tokens;
    final active = widget.controller.activeEvent;

    return Scaffold(
      backgroundColor: t.stageBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DynamicIslandPill(
                        event: active,
                        expanded: _islandExpanded,
                        logoStyle: widget.logoStyle,
                        onTap: () {
                          if (active != null) {
                            setState(() => _islandExpanded = !_islandExpanded);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: Icon(
                      switch (widget.colorScheme) {
                        IslandColorScheme.system => Icons.brightness_auto_outlined,
                        IslandColorScheme.light => Icons.light_mode_outlined,
                        IslandColorScheme.dark => Icons.dark_mode_outlined,
                      },
                      size: 14,
                      color: t.inkPrimary,
                    ),
                    label: Text(widget.colorScheme.label),
                    onPressed: _cycleScheme,
                    backgroundColor: t.panelBg,
                    side: BorderSide(color: t.panelBorder),
                    labelStyle: TextStyle(fontSize: 12, color: t.inkPrimary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (active != null) ...[
                      GlowingNotificationCard(
                        event: active,
                        tokens: t,
                        logoStyle: widget.logoStyle,
                        onReplyTap: () => _openReplySheet(active),
                        onDismiss: () => widget.controller.dismissActive(),
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (NativeIslandBridge.isSupported) ...[
                      _buildNativePermissionCard(),
                      const SizedBox(height: 16),
                    ],
                    _buildAppearanceSection(),
                    const SizedBox(height: 16),
                    _buildSimulatorSection(),
                    const SizedBox(height: 16),
                    _buildConnectionSection(),
                    const SizedBox(height: 16),
                    _buildHistorySection(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppearanceSection() {
    final t = _tokens;
    return _PanelCard(
      tokens: t,
      title: 'Appearance',
      subtitle: '对齐 Antigravity 手机端外观选项（图标自动区分浅色白底 / 深色黑底）',
      child: AppearancePanel(
        colorScheme: widget.colorScheme,
        logoStyle: widget.logoStyle,
        tokens: t,
        onColorSchemeChanged: widget.onColorSchemeChanged,
        onLogoStyleChanged: widget.onLogoStyleChanged,
      ),
    );
  }

  Future<void> _saveCutoutSettings() async {
    await NativeIslandBridge.saveSettings({
      'pillTopOffsetDp': _pillTopOffsetDp,
      'cutoutGapDp': _cutoutGapDp,
      'cardTopMarginDp': _cardTopMarginDp,
    });
  }

  Future<void> _previewOverlayOnHome({required bool expanded}) async {
    final event = widget.controller.activeEvent ?? IslandEvent.preset('ask2');
    await _saveCutoutSettings();
    final ok = await NativeIslandBridge.previewOnHome(
      event,
      isDark: widget.isDark,
      logoStyle: widget.logoStyle.name,
      startExpanded: expanded,
    );
    if (!mounted || ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('请先授予「显示在其他应用上层」悬浮窗权限'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildNativePermissionCard() {
    final t = _tokens;
    final deviceLabel = _deviceModel.isNotEmpty ? '（检测到 $_deviceModel）' : '';
    return _PanelCard(
      tokens: t,
      title: '系统权限与挖孔悬浮窗$deviceLabel',
      subtitle: '悬浮窗仅在你离开本 App 后弹出，不会再遮挡当前界面',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: NativeIslandBridge.requestNotificationPermission,
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.inkPrimary,
                  side: BorderSide(color: t.panelBorder),
                ),
                child: const Text('开启通知权限'),
              ),
              OutlinedButton(
                onPressed: NativeIslandBridge.requestOverlayPermission,
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.inkPrimary,
                  side: BorderSide(color: t.panelBorder),
                ),
                child: const Text('悬浮窗授权'),
              ),
              if (_isXiaomiHyperOS || NativeIslandBridge.isAndroid)
                OutlinedButton(
                  onPressed: NativeIslandBridge.openHyperOsPermissions,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.inkPrimary,
                    side: BorderSide(color: t.panelBorder),
                  ),
                  child: const Text('小米/红米 HyperOS 权限'),
                ),
            ],
          ),
          if (NativeIslandBridge.isAndroid) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () => _previewOverlayOnHome(expanded: false),
                  style: FilledButton.styleFrom(
                    backgroundColor: t.primaryCtaBg,
                    foregroundColor: t.primaryCtaInk,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text('桌面预览胶囊（黑岛）'),
                ),
                OutlinedButton(
                  onPressed: () => _previewOverlayOnHome(expanded: true),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.inkPrimary,
                    side: BorderSide(color: t.panelBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text('桌面预览卡片'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '挖孔位置微调（默认自动对齐前摄）',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: t.inkSecondary,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () {
                    setState(() {
                      _pillTopOffsetDp = 0;
                      _cutoutGapDp = 0;
                      _cardTopMarginDp = 6;
                    });
                    _saveCutoutSettings();
                  },
                  child: const Text('自动对齐', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _OffsetSlider(
              label: '垂直偏移',
              value: _pillTopOffsetDp,
              min: -12,
              max: 24,
              tokens: t,
              onChanged: (v) {
                setState(() => _pillTopOffsetDp = v);
                _saveCutoutSettings();
              },
            ),
            _OffsetSlider(
              label: '挖孔间距',
              value: _cutoutGapDp,
              min: 0,
              max: 68,
              tokens: t,
              zeroLabel: '自动',
              onChanged: (v) {
                setState(() => _cutoutGapDp = v);
                _saveCutoutSettings();
              },
            ),
            _OffsetSlider(
              label: '卡片间距',
              value: _cardTopMarginDp,
              min: 2,
              max: 28,
              tokens: t,
              onChanged: (v) {
                setState(() => _cardTopMarginDp = v);
                _saveCutoutSettings();
              },
            ),
            const SizedBox(height: 6),
            Text(
              '说明：HyperOS 原生超级岛仅对系统及白名单应用开放；本 App 使用挖孔胶囊悬浮窗还原同款位置。请在「HyperOS 权限」内同时打开「后台弹出界面」「自启动」与省电「无限制」。',
              style: TextStyle(fontSize: 11, color: t.inkMuted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSimulatorSection() {
    final t = _tokens;
    final presets = [
      ('ask2', '共2题待确认', IslandEventKind.pending),
      ('ask1', '单题待确认', IslandEventKind.pending),
      ('done', '任务已完成', IslandEventKind.completed),
      ('error', '执行报错', IslandEventKind.error),
      ('canceled', '用户中断', IslandEventKind.canceled),
      ('dismiss', '消除卡片', null),
    ];

    return _PanelCard(
      tokens: t,
      title: '事件模拟',
      subtitle: '未连接 Bridge 时直接驱动预览；已连接时同步广播给在线设备',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: presets.map((item) {
          final (preset, label, kind) = item;
          final dot = kind == null ? t.inkMuted : statusDotColor(kind, t);
          return ActionChip(
            avatar: kind == null
                ? Icon(Icons.close, size: 14, color: dot)
                : Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                  ),
            label: Text(label),
            onPressed: () => widget.controller.triggerPreset(preset),
            backgroundColor: t.inputBg,
            side: BorderSide(color: t.panelBorder),
            labelStyle: TextStyle(fontSize: 12.5, color: t.inkPrimary),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildConnectionSection() {
    final t = _tokens;
    final connected = widget.controller.status == BridgeConnectionStatus.connected;

    return _PanelCard(
      tokens: t,
      title: 'Bridge 连接（局域网 / Tailscale）',
      subtitle: widget.controller.statusMessage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _urlController,
            style: TextStyle(
              fontSize: 13,
              color: t.inkPrimary,
              fontFamilyFallback: IslandTheme.monoFontFallback,
            ),
            decoration: const InputDecoration(
              labelText: 'WebSocket URL（支持粘贴带 ?token= 的完整配对链接）',
              hintText: 'ws://192.168.31.250:19527/ws',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _tokenController,
            obscureText: _obscureToken,
            style: TextStyle(
              fontSize: 13,
              color: t.inkPrimary,
              fontFamilyFallback: IslandTheme.monoFontFallback,
            ),
            decoration: InputDecoration(
              labelText: '鉴权 Token',
              hintText: '运行 npm run pair 查看',
              suffixIcon: IconButton(
                tooltip: _obscureToken ? '显示 Token' : '隐藏 Token',
                onPressed: () => setState(() => _obscureToken = !_obscureToken),
                icon: Icon(
                  _obscureToken ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 18,
                  color: t.inkMuted,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    final (cleanUrl, cleanToken) = widget.controller.parsePairingInput(
                      _urlController.text,
                      _tokenController.text,
                    );
                    _urlController.text = cleanUrl;
                    _tokenController.text = cleanToken;
                    widget.controller.connect(wsUrl: cleanUrl, token: cleanToken);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: t.primaryCtaBg,
                    foregroundColor: t.primaryCtaInk,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Text(connected ? '重新连接' : '连接 Bridge'),
                ),
              ),
              if (connected ||
                  widget.controller.status == BridgeConnectionStatus.error) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: widget.controller.disconnectToDemo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.inkSecondary,
                    side: BorderSide(color: t.panelBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text('演示模式'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySection() {
    final t = _tokens;
    final history = widget.controller.snapshot.history;
    return _PanelCard(
      tokens: t,
      title: '最近通知 (${history.length})',
      subtitle: '点击任意记录展开详情与答复草稿',
      child: history.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '暂无事件记录',
                style: TextStyle(fontSize: 12.5, color: t.inkMuted),
              ),
            )
          : Column(
              children: history.take(6).map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openReplySheet(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: t.inputBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.panelBorder),
                      ),
                      child: Row(
                        children: [
                          AntigravityIconTile(
                            kind: item.kind,
                            tokens: t,
                            logoStyle: widget.logoStyle,
                            size: 28,
                            radius: 8,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.headline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: t.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.project} · ${item.badgeText.isNotEmpty ? item.badgeText : item.kind.name}',
                                  style: TextStyle(fontSize: 11.5, color: t.inkMuted),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, size: 16, color: t.inkMuted),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }
}

class _CompactSchemePill extends StatelessWidget {
  const _CompactSchemePill({
    required this.colorScheme,
    required this.tokens,
    required this.onChanged,
  });

  final IslandColorScheme colorScheme;
  final IslandTokens tokens;
  final ValueChanged<IslandColorScheme> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.panelBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tokens.panelBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: IslandColorScheme.values.map((scheme) {
          final selected = scheme == colorScheme;
          return GestureDetector(
            onTap: () => onChanged(scheme),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: selected
                    ? (tokens.isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : const Color(0xFF141619))
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                scheme.label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? (tokens.isDark ? tokens.inkPrimary : const Color(0xFFF6F5F2))
                      : tokens.inkMuted,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _PanelCard extends StatelessWidget {
  const _PanelCard({
    required this.tokens,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IslandTokens tokens;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.panelBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.panelBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: tokens.inkPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: tokens.inkMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _OffsetSlider extends StatelessWidget {
  const _OffsetSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.tokens,
    required this.onChanged,
    this.zeroLabel,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final IslandTokens tokens;
  final ValueChanged<double> onChanged;
  final String? zeroLabel;

  @override
  Widget build(BuildContext context) {
    final display = (zeroLabel != null && value.round() == 0)
        ? zeroLabel!
        : '${value.round()}dp';
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: TextStyle(fontSize: 11.5, color: tokens.inkMuted),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            display,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11,
              color: tokens.inkMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.tokens});

  final BridgeConnectionStatus status;
  final IslandTokens tokens;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      BridgeConnectionStatus.connected => ('已连接', tokens.dotCompleted),
      BridgeConnectionStatus.connecting => ('连接中', tokens.dotPending),
      BridgeConnectionStatus.error => ('断开', tokens.dotError),
      BridgeConnectionStatus.demo => ('演示模式', tokens.inkMuted),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: tokens.statusPillBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tokens.statusPillBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: tokens.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
