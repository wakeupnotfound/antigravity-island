enum IslandEventKind {
  pending,
  resolved,
  completed,
  error,
  canceled;

  static IslandEventKind fromWire(String? value) {
    switch (value) {
      case 'pending':
        return IslandEventKind.pending;
      case 'resolved':
        return IslandEventKind.resolved;
      case 'completed':
        return IslandEventKind.completed;
      case 'error':
        return IslandEventKind.error;
      case 'canceled':
        return IslandEventKind.canceled;
      default:
        return IslandEventKind.pending;
    }
  }
}

class IslandQuestion {
  const IslandQuestion({
    required this.question,
    required this.options,
    required this.isMultiSelect,
  });

  final String question;
  final List<String> options;
  final bool isMultiSelect;

  factory IslandQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    return IslandQuestion(
      question: json['question']?.toString() ?? '待确认问题',
      options: options,
      isMultiSelect: json['isMultiSelect'] == true || json['is_multi_select'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'question': question,
        'options': options,
        'isMultiSelect': isMultiSelect,
      };
}

class IslandEvent {
  const IslandEvent({
    required this.id,
    required this.kind,
    required this.source,
    required this.conversationId,
    required this.toolCallId,
    required this.project,
    required this.title,
    required this.headline,
    required this.badgeText,
    required this.ctaLabel,
    required this.compactLeading,
    required this.compactTrailing,
    required this.questionCount,
    required this.questions,
    required this.lastUserInput,
    required this.error,
    required this.terminationReason,
    required this.replyHint,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final IslandEventKind kind;
  final String source;
  final String conversationId;
  final String toolCallId;
  final String project;
  final String title;
  final String headline;
  final String badgeText;
  final String ctaLabel;
  final String compactLeading;
  final String compactTrailing;
  final int questionCount;
  final List<IslandQuestion> questions;
  final String lastUserInput;
  final String error;
  final String terminationReason;
  final String replyHint;
  final String createdAt;
  final String updatedAt;

  factory IslandEvent.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];
    final questions = rawQuestions is List
        ? rawQuestions
            .whereType<Map>()
            .map((m) => IslandQuestion.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : <IslandQuestion>[];
    return IslandEvent(
      id: json['id']?.toString() ?? '',
      kind: IslandEventKind.fromWire(json['kind']?.toString()),
      source: json['source']?.toString() ?? '',
      conversationId: json['conversationId']?.toString() ?? '',
      toolCallId: json['toolCallId']?.toString() ?? '',
      project: json['project']?.toString() ?? 'Antigravity',
      title: json['title']?.toString() ?? 'Antigravity 通知',
      headline: json['headline']?.toString() ?? '',
      badgeText: json['badgeText']?.toString() ?? '',
      ctaLabel: json['ctaLabel']?.toString() ?? '去回复',
      compactLeading: json['compactLeading']?.toString() ?? 'Antigravity',
      compactTrailing: json['compactTrailing']?.toString() ?? '',
      questionCount: (json['questionCount'] is num)
          ? (json['questionCount'] as num).toInt()
          : questions.length,
      questions: questions,
      lastUserInput: json['lastUserInput']?.toString() ?? '',
      error: json['error']?.toString() ?? '',
      terminationReason: json['terminationReason']?.toString() ?? '',
      replyHint: json['replyHint']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toNativePayload() => {
        'id': id,
        'kind': kind.name,
        'project': project,
        'title': title,
        'headline': headline,
        'badgeText': badgeText,
        'ctaLabel': ctaLabel,
        'compactLeading': compactLeading,
        'compactTrailing': compactTrailing,
        'questionCount': questionCount,
        'conversationId': conversationId,
      };

  /// Built-in demo presets matching the uploaded screenshot and Stop events.
  static IslandEvent preset(String name) {
    final now = DateTime.now().toIso8601String();
    switch (name) {
      case 'ask1':
        return IslandEvent(
          id: 'demo-ask1',
          kind: IslandEventKind.pending,
          source: 'demo:PreToolUse:ask_question',
          conversationId: 'demo-conv-island',
          toolCallId: 'tool-ask1',
          project: 'antigravity-island',
          title: 'Antigravity · 共 1 项待确认，点此回复',
          headline: '确认把灵动岛呼吸动效保留到省电模式吗？',
          badgeText: '共1题',
          ctaLabel: '去回复',
          compactLeading: '等你拍板 · 确认把灵动岛呼…',
          compactTrailing: '共1题',
          questionCount: 1,
          questions: const [
            IslandQuestion(
              question: '确认把灵动岛呼吸动效保留到省电模式吗？',
              options: ['(Recommended) 省电模式下关闭', '始终保留轻微呼吸'],
              isMultiSelect: false,
            ),
          ],
          lastUserInput: '优化灵动岛动效功耗',
          error: '',
          terminationReason: '',
          replyHint: '当前 Antigravity Hook 为只读通知契约；请回到对应会话提交最终选择。',
          createdAt: now,
          updatedAt: now,
        );
      case 'done':
        return IslandEvent(
          id: 'demo-done',
          kind: IslandEventKind.completed,
          source: 'demo:Stop',
          conversationId: 'demo-conv-build',
          toolCallId: '',
          project: 'antigravity-island',
          title: 'Antigravity · antigravity-island 任务已完成',
          headline: '「完成双端灵动岛通知与单元测试」已执行结束',
          badgeText: '已完成',
          ctaLabel: '查看结果',
          compactLeading: '已完成 · 「完成双端灵动岛…',
          compactTrailing: '查看',
          questionCount: 0,
          questions: const [],
          lastUserInput: '完成双端灵动岛通知与单元测试',
          error: '',
          terminationReason: 'NO_TOOL_CALL',
          replyHint: '回到 Antigravity 会话即可查看完整改动与测试结果。',
          createdAt: now,
          updatedAt: now,
        );
      case 'error':
        return IslandEvent(
          id: 'demo-error',
          kind: IslandEventKind.error,
          source: 'demo:Stop',
          conversationId: 'demo-conv-err',
          toolCallId: '',
          project: 'antigravity-island',
          title: 'Antigravity · antigravity-island 需要你处理',
          headline: 'Xcode 签名证书未配置：请在真机运行前选择 Development Team',
          badgeText: '出错',
          ctaLabel: '查看原因',
          compactLeading: '执行异常 · Xcode 签名…',
          compactTrailing: '处理',
          questionCount: 0,
          questions: const [],
          lastUserInput: '构建 iOS WidgetKit 扩展',
          error: 'Xcode 签名证书未配置：请在真机运行前选择 Development Team',
          terminationReason: 'ERROR',
          replyHint: '在 Xcode 打开 app/ios/Runner.xcworkspace 并设置 Signing & Capabilities。',
          createdAt: now,
          updatedAt: now,
        );
      case 'canceled':
        return IslandEvent(
          id: 'demo-cancel',
          kind: IslandEventKind.canceled,
          source: 'demo:Stop',
          conversationId: 'demo-conv-cancel',
          toolCallId: '',
          project: 'antigravity-island',
          title: 'Antigravity · antigravity-island 已中断',
          headline: '「批量生成多分辨率图标资源」已取消',
          badgeText: '已取消',
          ctaLabel: '查看详情',
          compactLeading: '已中断 · 「批量生成多分辨…',
          compactTrailing: '详情',
          questionCount: 0,
          questions: const [],
          lastUserInput: '批量生成多分辨率图标资源',
          error: '',
          terminationReason: 'USER_CANCELED',
          replyHint: '本轮任务已由用户中断，可回到会话继续。',
          createdAt: now,
          updatedAt: now,
        );
      case 'ask2':
      default:
        return IslandEvent(
          id: 'demo-ask2',
          kind: IslandEventKind.pending,
          source: 'demo:PreToolUse:ask_question',
          conversationId: 'demo-conv-island',
          toolCallId: 'tool-ask2',
          project: 'antigravity-island',
          title: 'Antigravity · 共 2 项待确认，点此回复',
          headline: '岛上头像想放大到哪一档？',
          badgeText: '共2题',
          ctaLabel: '去回复',
          compactLeading: '等你拍板 · 岛上头像想放…',
          compactTrailing: '共2题',
          questionCount: 2,
          questions: const [
            IslandQuestion(
              question: '岛上头像想放大到哪一档？',
              options: [
                '(Recommended) 24px 均衡档（与文字基线齐平）',
                '28px 醒目档（左右留白略收紧）',
                '32px 大图档（仅展开态显示）',
              ],
              isMultiSelect: false,
            ),
            IslandQuestion(
              question: '同时需要把「共2题」胶囊改成暖金色吗？',
              options: [
                '(Recommended) 展开卡片用暖金色，顶部黑岛用纯白',
                '两处都保持纯白更克制',
              ],
              isMultiSelect: false,
            ),
          ],
          lastUserInput: '调整灵动岛头像大小和间距',
          error: '',
          terminationReason: '',
          replyHint: '当前 Antigravity Hook 为只读通知契约；请回到对应会话提交最终选择。',
          createdAt: now,
          updatedAt: now,
        );
    }
  }
}

class IslandStateSnapshot {
  const IslandStateSnapshot({
    required this.activeEvent,
    required this.pending,
    required this.totalPendingQuestions,
    required this.history,
    required this.deviceCount,
  });

  final IslandEvent? activeEvent;
  final List<IslandEvent> pending;
  final int totalPendingQuestions;
  final List<IslandEvent> history;
  final int deviceCount;

  static const empty = IslandStateSnapshot(
    activeEvent: null,
    pending: [],
    totalPendingQuestions: 0,
    history: [],
    deviceCount: 0,
  );

  factory IslandStateSnapshot.fromJson(Map<String, dynamic> json) {
    final activeRaw = json['activeEvent'];
    final pendingRaw = json['pending'];
    final historyRaw = json['history'];

    return IslandStateSnapshot(
      activeEvent: activeRaw is Map
          ? IslandEvent.fromJson(Map<String, dynamic>.from(activeRaw))
          : null,
      pending: pendingRaw is List
          ? pendingRaw
              .whereType<Map>()
              .map((m) => IslandEvent.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      totalPendingQuestions: (json['totalPendingQuestions'] is num)
          ? (json['totalPendingQuestions'] as num).toInt()
          : 0,
      history: historyRaw is List
          ? historyRaw
              .whereType<Map>()
              .map((m) => IslandEvent.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      deviceCount: (json['deviceCount'] is num)
          ? (json['deviceCount'] as num).toInt()
          : 0,
    );
  }
}
