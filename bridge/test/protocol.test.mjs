import assert from 'node:assert/strict';
import test from 'node:test';
import {
  EVENT_KINDS,
  createSimulatedEvent,
  normalizeHookPayload,
} from '../src/protocol.mjs';

test('normalizes PreToolUse ask_question into pending island event', () => {
  const event = normalizeHookPayload(
    {
      hookEventName: 'PreToolUse',
      conversationId: 'conv-123',
      workspacePaths: ['/Users/demo/my-island-app'],
      lastUserInput: '调整头像',
      toolCall: {
        id: 'toolu_01',
        name: 'ask_question',
        args: {
          questions: [
            {
              question: '岛上头像想放大到哪一档？',
              options: ['(Recommended) 24px', '28px'],
              is_multi_select: false,
            },
            {
              question: '「共2题」改成金色吗？',
              options: ['改', '保持白色'],
              is_multi_select: true,
            },
          ],
        },
      },
    },
    '2026-12-31T03:00:00.000Z',
  );

  assert.ok(event);
  assert.equal(event.kind, EVENT_KINDS.PENDING);
  assert.equal(event.id, 'ask:conv-123:toolu_01');
  assert.equal(event.project, 'my-island-app');
  assert.equal(event.questionCount, 2);
  assert.equal(event.badgeText, '共2题');
  assert.equal(event.title, 'Antigravity · 共 2 项待确认，点此回复');
  assert.equal(event.headline, '岛上头像想放大到哪一档？');
  assert.equal(event.ctaLabel, '去回复');
  assert.equal(event.compactTrailing, '共2题');
  assert.equal(event.questions.length, 2);
  assert.equal(event.questions[1].isMultiSelect, true);
});

test('normalizes PostToolUse ask_question into resolved event', () => {
  const event = normalizeHookPayload({
    hookEventName: 'PostToolUse',
    conversationId: 'conv-123',
    toolCall: { id: 'toolu_01', name: 'ask_question' },
  });
  assert.equal(event.kind, EVENT_KINDS.RESOLVED);
  assert.equal(event.id, 'ask:conv-123:toolu_01');
});

test('ignores unrelated tool calls', () => {
  const event = normalizeHookPayload({
    hookEventName: 'PreToolUse',
    conversationId: 'conv-123',
    toolCall: { id: 'toolu_02', name: 'run_command', args: { CommandLine: 'ls' } },
  });
  assert.equal(event, null);
});

test('normalizes Stop events for completion, error, cancel, and ignores continuationActive', () => {
  const done = normalizeHookPayload({
    hookEventName: 'Stop',
    conversationId: 'conv-1',
    cwd: '/tmp/proj',
    terminationReason: 'NO_TOOL_CALL',
    lastUserInput: '运行测试',
  });
  assert.equal(done.kind, EVENT_KINDS.COMPLETED);
  assert.equal(done.ctaLabel, '查看结果');

  const err = normalizeHookPayload({
    hookEventName: 'Stop',
    conversationId: 'conv-1',
    terminationReason: 'ERROR',
    error: 'Build failed',
  });
  assert.equal(err.kind, EVENT_KINDS.ERROR);
  assert.equal(err.headline, 'Build failed');

  const cancel = normalizeHookPayload({
    hookEventName: 'Stop',
    conversationId: 'conv-1',
    terminationReason: 'USER_CANCELED',
  });
  assert.equal(cancel.kind, EVENT_KINDS.CANCELED);

  const ignored = normalizeHookPayload({
    hookEventName: 'Stop',
    conversationId: 'conv-1',
    terminationReason: 'NO_TOOL_CALL',
    continuationActive: true,
  });
  assert.equal(ignored, null);
});

test('simulated ask2 preset mirrors screenshot copy', () => {
  const sim = createSimulatedEvent('ask2');
  assert.equal(sim.headline, '岛上头像想放大到哪一档？');
  assert.equal(sim.badgeText, '共2题');
  assert.equal(sim.ctaLabel, '去回复');
});
