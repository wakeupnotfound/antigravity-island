import crypto from 'node:crypto';

const WS_GUID = '258EAFA5-E914-47DA-95CA-C5AB0C5B1111';
const MAX_FRAME_BYTES = 1024 * 1024; // 1 MiB

/**
 * Compute RFC 6455 Sec-WebSocket-Accept header.
 */
export function computeAcceptKey(clientKey) {
  return crypto
    .createHash('sha1')
    .update(clientKey.trim() + WS_GUID)
    .digest('base64');
}

/**
 * Encode a server->client WebSocket frame (unmasked per RFC 6455).
 */
export function encodeWsFrame(opcode, payloadBuffer = Buffer.alloc(0)) {
  const payload = Buffer.isBuffer(payloadBuffer)
    ? payloadBuffer
    : Buffer.from(payloadBuffer);
  const length = payload.length;

  let header;
  if (length < 126) {
    header = Buffer.alloc(2);
    header[1] = length;
  } else if (length < 65536) {
    header = Buffer.alloc(4);
    header[1] = 126;
    header.writeUInt16BE(length, 2);
  } else {
    header = Buffer.alloc(10);
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(length), 2);
  }
  header[0] = 0x80 | (opcode & 0x0f);
  return Buffer.concat([header, payload]);
}

/**
 * Minimal RFC 6455 WebSocket connection wrapper around a Node net.Socket.
 */
export class WsConnection {
  constructor(socket, { onText, onClose } = {}) {
    this.socket = socket;
    this.onText = onText;
    this.onClose = onClose;
    this.buffer = Buffer.alloc(0);
    this.fragmentOpcode = null;
    this.fragments = [];
    this.closed = false;

    socket.on('data', (chunk) => this.handleData(chunk));
    socket.on('close', () => this.finalizeClose());
    socket.on('error', () => this.finalizeClose());
  }

  sendText(text) {
    if (this.closed || this.socket.destroyed) return;
    this.socket.write(encodeWsFrame(0x1, Buffer.from(text, 'utf8')));
  }

  sendJson(value) {
    this.sendText(JSON.stringify(value));
  }

  ping() {
    if (this.closed || this.socket.destroyed) return;
    this.socket.write(encodeWsFrame(0x9));
  }

  close(code = 1000, reason = '') {
    if (this.closed) return;
    const reasonBuf = Buffer.from(reason, 'utf8');
    const payload = Buffer.alloc(2 + reasonBuf.length);
    payload.writeUInt16BE(code, 0);
    reasonBuf.copy(payload, 2);
    if (!this.socket.destroyed) {
      this.socket.write(encodeWsFrame(0x8, payload));
      this.socket.end();
    }
    this.finalizeClose();
  }

  finalizeClose() {
    if (this.closed) return;
    this.closed = true;
    this.onClose?.(this);
  }

  handleData(chunk) {
    if (this.closed) return;
    this.buffer = Buffer.concat([this.buffer, chunk]);

    while (this.buffer.length >= 2) {
      const byte0 = this.buffer[0];
      const byte1 = this.buffer[1];
      const fin = Boolean(byte0 & 0x80);
      const opcode = byte0 & 0x0f;
      const masked = Boolean(byte1 & 0x80);
      let payloadLen = byte1 & 0x7f;
      let offset = 2;

      if (payloadLen === 126) {
        if (this.buffer.length < 4) return;
        payloadLen = this.buffer.readUInt16BE(2);
        offset = 4;
      } else if (payloadLen === 127) {
        if (this.buffer.length < 10) return;
        const bigLen = this.buffer.readBigUInt64BE(2);
        if (bigLen > BigInt(MAX_FRAME_BYTES)) {
          this.close(1009, 'frame_too_large');
          return;
        }
        payloadLen = Number(bigLen);
        offset = 10;
      }

      if (payloadLen > MAX_FRAME_BYTES) {
        this.close(1009, 'frame_too_large');
        return;
      }

      const maskLen = masked ? 4 : 0;
      const totalLen = offset + maskLen + payloadLen;
      if (this.buffer.length < totalLen) return;

      let payload = this.buffer.subarray(offset + maskLen, totalLen);
      if (masked) {
        const mask = this.buffer.subarray(offset, offset + 4);
        const unmasked = Buffer.alloc(payloadLen);
        for (let i = 0; i < payloadLen; i += 1) {
          unmasked[i] = payload[i] ^ mask[i & 3];
        }
        payload = unmasked;
      }

      this.buffer = this.buffer.subarray(totalLen);
      this.processFrame(fin, opcode, payload);
    }
  }

  processFrame(fin, opcode, payload) {
    if (opcode === 0x8) {
      this.close(1000);
      return;
    }
    if (opcode === 0x9) {
      if (!this.socket.destroyed) this.socket.write(encodeWsFrame(0xa, payload));
      return;
    }
    if (opcode === 0xa) {
      return;
    }

    if (opcode === 0x1 || opcode === 0x2) {
      if (fin) {
        if (opcode === 0x1) this.onText?.(payload.toString('utf8'), this);
      } else {
        this.fragmentOpcode = opcode;
        this.fragments = [payload];
      }
      return;
    }

    if (opcode === 0x0 && this.fragmentOpcode !== null) {
      this.fragments.push(payload);
      if (fin) {
        const joined = Buffer.concat(this.fragments);
        const origOpcode = this.fragmentOpcode;
        this.fragmentOpcode = null;
        this.fragments = [];
        if (origOpcode === 0x1) this.onText?.(joined.toString('utf8'), this);
      }
    }
  }
}
