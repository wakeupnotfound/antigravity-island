import fs from 'node:fs';
import path from 'node:path';
import { EVENT_KINDS } from './protocol.mjs';

const MAX_HISTORY = 50;

/**
 * Tracks active pending questions, latest alert banner, history, and registered push tokens.
 */
export class IslandStore {
  constructor(stateFile = null) {
    this.stateFile = stateFile;
    this.activePending = new Map();
    this.latestAlert = null;
    this.history = [];
    this.devices = new Map();
    this.load();
  }

  load() {
    if (!this.stateFile || !fs.existsSync(this.stateFile)) return;
    try {
      const parsed = JSON.parse(fs.readFileSync(this.stateFile, 'utf8'));
      if (Array.isArray(parsed.activePending)) {
        for (const item of parsed.activePending) {
          if (item?.id) this.activePending.set(item.id, item);
        }
      }
      if (parsed.latestAlert?.id) {
        this.latestAlert = parsed.latestAlert;
      }
      if (Array.isArray(parsed.history)) {
        this.history = parsed.history.slice(0, MAX_HISTORY);
      }
      if (Array.isArray(parsed.devices)) {
        for (const dev of parsed.devices) {
          if (dev?.id) this.devices.set(dev.id, dev);
        }
      }
    } catch {
      // Ignore corrupt snapshot files and start clean.
    }
  }

  save() {
    if (!this.stateFile) return;
    try {
      fs.mkdirSync(path.dirname(this.stateFile), { recursive: true });
      const payload = {
        activePending: Array.from(this.activePending.values()),
        latestAlert: this.latestAlert,
        history: this.history.slice(0, MAX_HISTORY),
        devices: Array.from(this.devices.values()),
      };
      fs.writeFileSync(this.stateFile, JSON.stringify(payload, null, 2), {
        mode: 0o600,
      });
    } catch {
      // Non-fatal persistence error; keep serving in memory.
    }
  }

  applyEvent(event, { prioritizeLatest = false } = {}) {
    if (!event || !event.kind) return this.snapshot();

    if (event.kind === EVENT_KINDS.PENDING) {
      this.activePending.set(event.id, event);
      this.latestAlert = event;
      this.pushHistory(event);
    } else if (event.kind === EVENT_KINDS.RESOLVED) {
      this.resolveMatching(event);
      this.pushHistory(event);
    } else {
      // Stop event (completed / error / canceled) supersedes stale pending entries
      // for the same conversation so the island reflects the real state.
      for (const [id, pending] of this.activePending.entries()) {
        if (pending.conversationId === event.conversationId) {
          this.activePending.delete(id);
        }
      }
      if (prioritizeLatest) {
        this.activePending.clear();
      }
      this.latestAlert = event;
      this.pushHistory(event);
    }

    this.save();
    return this.snapshot();
  }

  resolveMatching(resolvedEvent) {
    if (resolvedEvent.toolCallId) {
      const exactKey = `ask:${resolvedEvent.conversationId}:${resolvedEvent.toolCallId}`;
      if (this.activePending.delete(exactKey)) {
        this.reconcileLatestAlert();
        return true;
      }
    }

    let removed = false;
    for (const [id, pending] of this.activePending.entries()) {
      if (pending.conversationId === resolvedEvent.conversationId) {
        this.activePending.delete(id);
        removed = true;
      }
    }
    this.reconcileLatestAlert();
    return removed;
  }

  dismiss(eventId) {
    if (!eventId) {
      this.activePending.clear();
      this.latestAlert = null;
      this.save();
      return this.snapshot();
    }
    this.activePending.delete(eventId);
    if (this.latestAlert?.id === eventId) {
      this.reconcileLatestAlert();
    }
    this.save();
    return this.snapshot();
  }

  registerDevice(device) {
    const id = String(device.id ?? '').trim();
    const platform = String(device.platform ?? '').trim().toLowerCase();
    if (!id || (platform !== 'ios' && platform !== 'android' && platform !== 'web')) {
      throw new Error('Device requires valid id and platform (ios|android|web).');
    }
    const record = {
      id,
      platform,
      name: String(device.name ?? `${platform} device`),
      pushToken: String(device.pushToken ?? ''),
      liveActivityToken: String(device.liveActivityToken ?? ''),
      updatedAt: new Date().toISOString(),
    };
    this.devices.set(id, record);
    this.save();
    return record;
  }

  reconcileLatestAlert() {
    const remaining = Array.from(this.activePending.values()).sort((a, b) =>
      b.updatedAt.localeCompare(a.updatedAt),
    );
    if (remaining.length > 0) {
      this.latestAlert = remaining[0];
    } else if (this.latestAlert?.kind === EVENT_KINDS.PENDING) {
      this.latestAlert = null;
    }
  }

  pushHistory(event) {
    this.history.unshift(event);
    if (this.history.length > MAX_HISTORY) {
      this.history.length = MAX_HISTORY;
    }
  }

  snapshot() {
    const pendingList = Array.from(this.activePending.values()).sort((a, b) =>
      b.updatedAt.localeCompare(a.updatedAt),
    );
    const totalPendingQuestions = pendingList.reduce(
      (sum, item) => sum + (Number(item.questionCount) || 0),
      0,
    );
    return {
      updatedAt: new Date().toISOString(),
      activeEvent: pendingList[0] ?? this.latestAlert ?? null,
      pending: pendingList,
      totalPendingQuestions,
      history: this.history.slice(0, 20),
      deviceCount: this.devices.size,
    };
  }
}
