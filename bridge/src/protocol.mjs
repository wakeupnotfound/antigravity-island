import crypto from 'node:crypto';
import path from 'node:path';

export const EVENT_KINDS = Object.freeze({
  PENDING: 'pending',
  RESOLVED: 'resolved',
  COMPLETED: 'completed',
  ERROR: 'error',
  CANCELED: 'canceled',
});

/**
 * Derive a short, human-friendly project/workspace label from cwd or workspacePaths.
 */
export function deriveProjectLabel(payload) {
  const candidate =
    (Array.isArray(payload?.workspacePaths) && payload.workspacePaths[0]) ||
    payload?.cwd ||
    '';
  if (!candidate || typeof candidate !== 'string') return 'Antigravity';
  const base = path.basename(candidate.replace(/[/\\]+$/, ''));
  return base || 'Antigravity';
}

/**
 * Normalize a single ask_question item from Antigravity hook args.
 */
function normalizeQuestion(raw, index) {
  const text =
    typeof raw?.question === 'string' && raw.question.trim()
      ? raw.question.trim()
      : `待确认问题 ${index + 1}`;
  const options = Array.isArray(raw?.options)
    ? raw.options
        .filter((item) => typeof item === 'string' && item.trim())
        .map((item) => item.trim())
    : [];
  return {
    question: text,
    options,
    isMultiSelect: Boolean(raw?.is_multi_select ?? raw?.isMultiSelect),
  };
}

/**
 * Build a concise Dynamic Island capsule summary matching the screenshot phrasing.
 */
export function buildCompactText(kind, headline, count) {
  const snippet = headline.replace(/\s+/g, ' ').trim();
  switch (kind) {
    case EVENT_KINDS.PENDING: {
      const short = snippet.length > 10 ? `${snippet.slice(0, 10)}…` : snippet;
      return {
        leading: `等你拍板 · ${short}`,
        trailing: `共${Math.max(1, count)}题`,
      };
    }
    case EVENT_KINDS.COMPLETED: {
      const short = snippet.length > 12 ? `${snippet.slice(0, 12)}…` : snippet;
      return { leading: `已完成 · ${short}`, trailing: '查看' };
    }
    case EVENT_KINDS.ERROR: {
      const short = snippet.length > 12 ? `${snippet.slice(0, 12)}…` : snippet;
      return { leading: `执行异常 · ${short}`, trailing: '处理' };
    }
    case EVENT_KINDS.CANCELED: {
      const short = snippet.length > 12 ? `${snippet.slice(0, 12)}…` : snippet;
      return { leading: `已中断 · ${short}`, trailing: '详情' };
    }
    default:
      return { leading: 'Antigravity 待命中', trailing: '' };
  }
}

/**
 * Convert raw Antigravity hook stdin JSON (camelCase protojson) into a normalized IslandEvent.
 * Returns null if the hook payload does not map to a user-facing notification.
 */
export function normalizeHookPayload(payload, now = new Date().toISOString()) {
  if (!payload || typeof payload !== 'object') return null;

  const hookEvent = payload.hookEventName;
  const conversationId = String(payload.conversationId ?? 'unknown-conversation');
  const project = deriveProjectLabel(payload);
  const toolName = String(payload.toolCall?.name ?? '');
  const toolCallId = String(payload.toolCall?.id ?? '');

  if (hookEvent === 'PreToolUse' && toolName === 'ask_question') {
    const rawQuestions = Array.isArray(payload.toolCall?.args?.questions)
      ? payload.toolCall.args.questions
      : [];
    const questions =
      rawQuestions.length > 0
        ? rawQuestions.map(normalizeQuestion)
        : [
            {
              question: 'Antigravity 有新的待确认问题',
              options: [],
              isMultiSelect: false,
            },
          ];
    const headline = questions[0].question;
    const count = questions.length;
    const compact = buildCompactText(EVENT_KINDS.PENDING, headline, count);
    const id = toolCallId
      ? `ask:${conversationId}:${toolCallId}`
      : `ask:${conversationId}:${crypto.randomUUID()}`;

    return {
      id,
      kind: EVENT_KINDS.PENDING,
      source: 'hook:PreToolUse:ask_question',
      conversationId,
      toolCallId,
      project,
      title: `Antigravity · 共 ${count} 项待确认，点此回复`,
      headline,
      badgeText: `共${count}题`,
      ctaLabel: '去回复',
      compactLeading: compact.leading,
      compactTrailing: compact.trailing,
      questionCount: count,
      questions,
      lastUserInput: String(payload.lastUserInput ?? ''),
      error: '',
      terminationReason: '',
      replyHint: '当前 Antigravity Hook 为只读通知契约；请回到对应会话提交最终选择。',
      createdAt: now,
      updatedAt: now,
    };
  }

  if (hookEvent === 'PostToolUse' && toolName === 'ask_question') {
    const id = toolCallId ? `ask:${conversationId}:${toolCallId}` : '';
    return {
      id: id || `resolved:${conversationId}:${crypto.randomUUID()}`,
      kind: EVENT_KINDS.RESOLVED,
      source: 'hook:PostToolUse:ask_question',
      conversationId,
      toolCallId,
      project,
      title: 'Antigravity · 问题已确认',
      headline: '已收到答复，任务继续执行',
      badgeText: '',
      ctaLabel: '知道了',
      compactLeading: '已确认 · 继续执行中',
      compactTrailing: '',
      questionCount: 0,
      questions: [],
      lastUserInput: String(payload.lastUserInput ?? ''),
      error: typeof payload.error === 'string' ? payload.error : '',
      terminationReason: '',
      replyHint: '',
      createdAt: now,
      updatedAt: now,
    };
  }

  if (hookEvent === 'Stop') {
    const reason = String(payload.terminationReason ?? 'NO_TOOL_CALL');
    const errorText = typeof payload.error === 'string' ? payload.error.trim() : '';
    const lastInput = String(payload.lastUserInput ?? '').trim();

    // Ignore intermediate continuation hooks to avoid spamming the phone mid-loop.
    if (payload.continuationActive === true && reason === 'NO_TOOL_CALL') {
      return null;
    }

    let kind = EVENT_KINDS.COMPLETED;
    let title = `Antigravity · ${project} 任务已完成`;
    let headline = lastInput
      ? `「${truncate(lastInput, 26)}」已执行结束`
      : '本轮任务已完成，等待你的下一步指令';
    let badgeText = '已完成';
    let ctaLabel = '查看结果';

    if (
      reason === 'ERROR' ||
      reason === 'MAX_INVOCATIONS' ||
      reason === 'MAX_FORCED_INVOCATIONS' ||
      reason === 'MAX_TOKEN_BUDGET_EXCEEDED' ||
      errorText !== ''
    ) {
      kind = EVENT_KINDS.ERROR;
      title = `Antigravity · ${project} 需要你处理`;
      headline = errorText
        ? truncate(errorText, 48)
        : `执行因 ${reason} 停止，点击查看详情`;
      badgeText = reason === 'ERROR' ? '出错' : '中断';
      ctaLabel = '查看原因';
    } else if (reason === 'USER_CANCELED') {
      kind = EVENT_KINDS.CANCELED;
      title = `Antigravity · ${project} 已中断`;
      headline = lastInput
        ? `「${truncate(lastInput, 24)}」已取消`
        : '本轮任务已由用户取消';
      badgeText = '已取消';
      ctaLabel = '查看详情';
    }

    const compact = buildCompactText(kind, headline, 0);

    return {
      id: `stop:${conversationId}:${Date.now()}:${crypto.randomBytes(3).toString('hex')}`,
      kind,
      source: 'hook:Stop',
      conversationId,
      toolCallId: '',
      project,
      title,
      headline,
      badgeText,
      ctaLabel,
      compactLeading: compact.leading,
      compactTrailing: compact.trailing,
      questionCount: 0,
      questions: [],
      lastUserInput: lastInput,
      error: errorText,
      terminationReason: reason,
      replyHint: '回到 Antigravity 会话即可查看完整改动、测试结果或继续提问。',
      createdAt: now,
      updatedAt: now,
    };
  }

  return null;
}

/**
 * Create a realistic simulated event (used by CLI `simulate` and preview UI).
 */
export function createSimulatedEvent(preset = 'ask2', custom = {}) {
  const now = new Date().toISOString();
  if (preset === 'ask1') {
    return normalizeHookPayload(
      {
        hookEventName: 'PreToolUse',
        conversationId: custom.conversationId ?? 'demo-conv-island',
        cwd: custom.cwd ?? '/Users/demo/antigravity-island',
        lastUserInput: '优化灵动岛图标尺寸与留白',
        toolCall: {
          id: custom.toolCallId ?? `sim-${Date.now()}`,
          name: 'ask_question',
          args: {
            questions: [
              {
                question: '确认把灵动岛默认呼吸动效保留到省电模式吗？',
                options: ['(Recommended) 省电模式下关闭', '始终保留轻微呼吸'],
                is_multi_select: false,
              },
            ],
          },
        },
      },
      now,
    );
  }

  if (preset === 'done') {
    return normalizeHookPayload(
      {
        hookEventName: 'Stop',
        conversationId: custom.conversationId ?? 'demo-conv-build',
        cwd: custom.cwd ?? '/Users/demo/antigravity-island',
        lastUserInput: '完成双端灵动岛通知与单元测试',
        terminationReason: 'NO_TOOL_CALL',
        fullyIdle: true,
        continuationActive: false,
      },
      now,
    );
  }

  if (preset === 'error') {
    return normalizeHookPayload(
      {
        hookEventName: 'Stop',
        conversationId: custom.conversationId ?? 'demo-conv-err',
        cwd: custom.cwd ?? '/Users/demo/antigravity-island',
        lastUserInput: '构建 iOS WidgetKit 扩展',
        terminationReason: 'ERROR',
        error: 'Xcode 签名证书未配置：请在真机运行前选择 Development Team',
        fullyIdle: true,
        continuationActive: false,
      },
      now,
    );
  }

  if (preset === 'canceled') {
    return normalizeHookPayload(
      {
        hookEventName: 'Stop',
        conversationId: custom.conversationId ?? 'demo-conv-cancel',
        cwd: custom.cwd ?? '/Users/demo/antigravity-island',
        lastUserInput: '批量生成多分辨率图标资源',
        terminationReason: 'USER_CANCELED',
        fullyIdle: true,
        continuationActive: false,
      },
      now,
    );
  }

  // Default: mirrors the uploaded screenshot (`共2题`, `岛上头像想放大到哪一档？`)
  return normalizeHookPayload(
    {
      hookEventName: 'PreToolUse',
      conversationId: custom.conversationId ?? 'demo-conv-island',
      cwd: custom.cwd ?? '/Users/demo/antigravity-island',
      lastUserInput: '调整灵动岛头像大小和间距',
      toolCall: {
        id: custom.toolCallId ?? `sim-${Date.now()}`,
        name: 'ask_question',
        args: {
          questions: [
            {
              question: '岛上头像想放大到哪一档？',
              options: [
                '(Recommended) 24px 均衡档（与文字基线齐平）',
                '28px 醒目档（左右留白略收紧）',
                '32px 大图档（仅展开态显示）',
              ],
              is_multi_select: false,
            },
            {
              question: '同时需要把「共2题」胶囊改成暖金色吗？',
              options: [
                '(Recommended) 展开卡片用暖金色，顶部黑岛用纯白',
                '两处都保持纯白更克制',
              ],
              is_multi_select: false,
            },
          ],
        },
      },
    },
    now,
  );
}

function truncate(text, max) {
  return text.length > max ? `${text.slice(0, max)}…` : text;
}
