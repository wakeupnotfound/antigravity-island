/**
 * Pluggable remote push adapters reserved for background delivery when the phone
 * is outside LAN/Tailscale or the app process has been suspended by the OS.
 */

export class PushAdapter {
  constructor(name) {
    this.name = name;
  }
  get enabled() {
    return false;
  }
  /**
   * @param {object} _event Normalized IslandEvent
   * @param {Array<object>} _devices Registered device records
   * @returns {Promise<{adapter: string, sent: number, skipped: number, reason?: string}>}
   */
  async send(_event, _devices) {
    return { adapter: this.name, sent: 0, skipped: _devices.length, reason: 'not_configured' };
  }
}

/**
 * APNs Live Activity + Standard Alert push adapter (iOS).
 * Wire your `.p8` Auth Key JWT signing and HTTP/2 client against:
 * - Sandbox:    https://api.sandbox.push.apple.com/3/device/<token>
 * - Production: https://api.push.apple.com/3/device/<token>
 * Headers for Live Activity updates:
 * - apns-push-type: liveactivity
 * - apns-topic: <bundleId>.push-type.liveactivity
 */
export class ApnsAdapter extends PushAdapter {
  constructor(config = {}) {
    super('apns');
    this.config = config;
  }

  get enabled() {
    return Boolean(
      this.config.enabled &&
        this.config.teamId &&
        this.config.keyId &&
        this.config.bundleId &&
        this.config.privateKeyPath,
    );
  }

  buildLiveActivityPayload(event) {
    const timestamp = Math.floor(Date.now() / 1000);
    return {
      aps: {
        timestamp,
        event: event.kind === 'resolved' ? 'end' : 'update',
        'content-state': {
          kind: event.kind,
          title: event.title,
          headline: event.headline,
          badgeText: event.badgeText,
          ctaLabel: event.ctaLabel,
          compactLeading: event.compactLeading,
          compactTrailing: event.compactTrailing,
          questionCount: event.questionCount,
        },
        alert: {
          title: event.title,
          body: event.headline,
        },
      },
    };
  }

  async send(event, devices) {
    const iosDevices = devices.filter(
      (d) => d.platform === 'ios' && (d.liveActivityToken || d.pushToken),
    );
    if (!this.enabled) {
      return {
        adapter: this.name,
        sent: 0,
        skipped: iosDevices.length,
        reason: 'apns_disabled_stub',
      };
    }
    // Reserved integration point for HTTP/2 APNs delivery with ES256 JWT.
    const _payload = this.buildLiveActivityPayload(event);
    return {
      adapter: this.name,
      sent: 0,
      skipped: iosDevices.length,
      reason: 'apns_transport_not_wired',
      payloadPreview: _payload,
    };
  }
}

/**
 * FCM HTTP v1 high-priority data push adapter (Android).
 * Wire your Firebase Service Account OAuth2 token against:
 * - https://fcm.googleapis.com/v1/projects/<projectId>/messages:send
 */
export class FcmAdapter extends PushAdapter {
  constructor(config = {}) {
    super('fcm');
    this.config = config;
  }

  get enabled() {
    return Boolean(
      this.config.enabled &&
        this.config.projectId &&
        this.config.serviceAccountPath,
    );
  }

  buildDataPayload(event, token) {
    return {
      message: {
        token,
        android: {
          priority: 'HIGH',
          ttl: '120s',
        },
        data: {
          id: event.id,
          kind: event.kind,
          title: event.title,
          headline: event.headline,
          badgeText: event.badgeText,
          ctaLabel: event.ctaLabel,
          compactLeading: event.compactLeading,
          compactTrailing: event.compactTrailing,
          questionCount: String(event.questionCount ?? 0),
          conversationId: event.conversationId ?? '',
          questionsJson: JSON.stringify(event.questions ?? []),
        },
      },
    };
  }

  async send(event, devices) {
    const androidDevices = devices.filter(
      (d) => d.platform === 'android' && d.pushToken,
    );
    if (!this.enabled) {
      return {
        adapter: this.name,
        sent: 0,
        skipped: androidDevices.length,
        reason: 'fcm_disabled_stub',
      };
    }
    return {
      adapter: this.name,
      sent: 0,
      skipped: androidDevices.length,
      reason: 'fcm_transport_not_wired',
    };
  }
}

export class PushDispatcher {
  constructor(adapters = []) {
    this.adapters = adapters;
  }

  status() {
    return this.adapters.map((adapter) => ({
      name: adapter.name,
      enabled: adapter.enabled,
    }));
  }

  async dispatch(event, devicesMap) {
    const devices = Array.from(devicesMap.values());
    if (devices.length === 0 || this.adapters.length === 0) return [];
    const results = [];
    for (const adapter of this.adapters) {
      try {
        results.push(await adapter.send(event, devices));
      } catch (err) {
        results.push({
          adapter: adapter.name,
          sent: 0,
          skipped: devices.length,
          reason: err instanceof Error ? err.message : String(err),
        });
      }
    }
    return results;
  }
}
