package com.juheng.antigravity_island

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.Base64
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.EOFException
import java.io.InputStream
import java.io.OutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.security.SecureRandom
import java.util.concurrent.atomic.AtomicBoolean
import javax.net.ssl.SSLSocketFactory

/**
 * Pure-Kotlin RFC 6455 background WebSocket foreground service so Antigravity events
 * continue arriving on Redmi K80 / HyperOS even after leaving the app to the home screen.
 * Requires zero external Gradle dependencies.
 */
class IslandForegroundService : Service() {
  private val running = AtomicBoolean(false)
  private val mainHandler = Handler(Looper.getMainLooper())
  private var workerThread: Thread? = null
  @Volatile private var activeSocket: Socket? = null

  override fun onBind(intent: Intent?): IBinder? = null

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    if (intent?.action == ACTION_STOP) {
      stopListener()
      stopForeground(STOP_FOREGROUND_REMOVE)
      stopSelf()
      return START_NOT_STICKY
    }

    ensureKeeperChannel()
    startForeground(KEEPER_NOTIFICATION_ID, buildKeeperNotification("正在后台监听 Bridge…"))

    val wsUrl = intent?.getStringExtra("wsUrl") ?: IslandPrefs.wsUrl(this)
    val token = intent?.getStringExtra("token") ?: IslandPrefs.token(this)

    if (wsUrl.isBlank()) {
      updateKeeperText("未配置 Bridge 地址")
      return START_NOT_STICKY
    }

    restartListener(wsUrl.trim(), token.trim())
    return START_STICKY
  }

  private fun restartListener(wsUrl: String, token: String) {
    stopListener()
    running.set(true)
    workerThread = Thread({
      while (running.get()) {
        try {
          connectAndRead(wsUrl, token)
        } catch (_: Throwable) {
          if (running.get()) {
            updateKeeperText("Bridge 重连中…")
          }
        }
        if (running.get()) {
          try {
            Thread.sleep(4000)
          } catch (_: InterruptedException) {
            break
          }
        }
      }
    }, "ag-island-ws").apply {
      isDaemon = true
      start()
    }
  }

  private fun stopListener() {
    running.set(false)
    try {
      activeSocket?.close()
    } catch (_: Throwable) {
    }
    activeSocket = null
    workerThread?.interrupt()
    workerThread = null
  }

  private fun connectAndRead(rawUrl: String, token: String) {
    val parsed = Uri.parse(rawUrl)
    val isSecure = parsed.scheme.equals("wss", ignoreCase = true)
    val host = parsed.host ?: throw IllegalArgumentException("Missing host")
    val port = if (parsed.port != -1) parsed.port else if (isSecure) 443 else 80
    val basePath = if (parsed.path.isNullOrEmpty()) "/ws" else parsed.path!!

    val query = buildString {
      val existing = parsed.encodedQuery
      if (!existing.isNullOrEmpty()) {
        append(existing)
      }
      if (token.isNotEmpty() && !(existing?.contains("token=") == true)) {
        if (isNotEmpty()) append("&")
        append("token=")
        append(Uri.encode(token))
      }
    }
    val requestTarget = if (query.isNotEmpty()) "$basePath?$query" else basePath

    val socket = if (isSecure) {
      SSLSocketFactory.getDefault().createSocket()
    } else {
      Socket()
    }
    activeSocket = socket
    socket.soTimeout = 60_000
    socket.connect(InetSocketAddress(host, port), 8_000)

    val out = socket.getOutputStream()
    val input = BufferedInputStream(socket.getInputStream())

    val keyBytes = ByteArray(16)
    SecureRandom().nextBytes(keyBytes)
    val wsKey = Base64.encodeToString(keyBytes, Base64.NO_WRAP)

    val handshake = buildString {
      append("GET $requestTarget HTTP/1.1\r\n")
      append("Host: $host:$port\r\n")
      append("Upgrade: websocket\r\n")
      append("Connection: Upgrade\r\n")
      append("Sec-WebSocket-Key: $wsKey\r\n")
      append("Sec-WebSocket-Version: 13\r\n\r\n")
    }
    out.write(handshake.toByteArray(Charsets.UTF_8))
    out.flush()

    val statusLine = readHttpHeaders(input)
    if (!statusLine.contains("101")) {
      throw IllegalStateException("WS handshake failed: $statusLine")
    }

    updateKeeperText("后台监听已连接 · $host")

    while (running.get() && !socket.isClosed) {
      val frame = readFrame(input) ?: break
      when (frame.opcode) {
        0x1 -> handleTextFrame(frame.payload.toString(Charsets.UTF_8))
        0x8 -> break
        0x9 -> writeClientFrame(out, 0xA, frame.payload) // pong
      }
    }
  }

  private fun readHttpHeaders(input: InputStream): String {
    val buffer = StringBuilder()
    var tail = 0
    while (true) {
      val b = input.read()
      if (b == -1) throw EOFException("Unexpected EOF during WS handshake")
      buffer.append(b.toChar())
      tail = ((tail shl 8) or (b and 0xFF)) and 0xFFFFFFFF.toInt()
      if (tail == 0x0D0A0D0A) break
      if (buffer.length > 16384) throw IllegalStateException("Headers too large")
    }
    return buffer.toString().lineSequence().firstOrNull() ?: ""
  }

  private data class WsFrame(val opcode: Int, val payload: ByteArray)

  private fun readFrame(input: InputStream): WsFrame? {
    val b0 = input.read()
    if (b0 == -1) return null
    val b1 = input.read()
    if (b1 == -1) return null

    val opcode = b0 and 0x0F
    val masked = (b1 and 0x80) != 0
    var len = (b1 and 0x7F).toLong()

    if (len == 126L) {
      val hi = input.read()
      val lo = input.read()
      if (hi == -1 || lo == -1) return null
      len = ((hi shl 8) or lo).toLong()
    } else if (len == 127L) {
      var ext = 0L
      repeat(8) {
        val next = input.read()
        if (next == -1) return null
        ext = (ext shl 8) or (next and 0xFF).toLong()
      }
      len = ext
    }

    if (len > 1024L * 1024L) throw IllegalStateException("Frame too large")

    val maskKey = if (masked) readExact(input, 4) else null
    val payload = readExact(input, len.toInt())
    if (maskKey != null) {
      for (i in payload.indices) {
        payload[i] = (payload[i].toInt() xor maskKey[i and 3].toInt()).toByte()
      }
    }
    return WsFrame(opcode, payload)
  }

  private fun readExact(input: InputStream, count: Int): ByteArray {
    val buf = ByteArray(count)
    var offset = 0
    while (offset < count) {
      val read = input.read(buf, offset, count - offset)
      if (read == -1) throw EOFException("Unexpected EOF")
      offset += read
    }
    return buf
  }

  private fun writeClientFrame(out: OutputStream, opcode: Int, payload: ByteArray) {
    val mask = ByteArray(4)
    SecureRandom().nextBytes(mask)
    val outLen = payload.size
    out.write(0x80 or (opcode and 0x0F))
    when {
      outLen < 126 -> out.write(0x80 or outLen)
      outLen < 65536 -> {
        out.write(0x80 or 126)
        out.write((outLen shr 8) and 0xFF)
        out.write(outLen and 0xFF)
      }
      else -> {
        out.write(0x80 or 127)
        val big = outLen.toLong()
        for (i in 7 downTo 0) out.write(((big shr (i * 8)) and 0xFF).toInt())
      }
    }
    out.write(mask)
    val maskedPayload = ByteArray(outLen)
    for (i in 0 until outLen) {
      maskedPayload[i] = (payload[i].toInt() xor mask[i and 3].toInt()).toByte()
    }
    out.write(maskedPayload)
    out.flush()
  }

  private fun handleTextFrame(raw: String) {
    val json = try {
      JSONObject(raw)
    } catch (_: Throwable) {
      return
    }
    val type = json.optString("type")
    if (type != "event" && type != "state") return

    val state = json.optJSONObject("state") ?: return
    val active = state.optJSONObject("activeEvent")

    mainHandler.post {
      if (active == null) {
        IslandNotificationHelper.cancel(this)
        IslandOverlayService.dismiss(this)
        return@post
      }
      val payload = mapOf<String, Any?>(
        "id" to active.optString("id"),
        "kind" to active.optString("kind", "pending"),
        "project" to active.optString("project", "Antigravity"),
        "title" to active.optString("title", "Antigravity 通知"),
        "headline" to active.optString("headline"),
        "badgeText" to active.optString("badgeText"),
        "ctaLabel" to active.optString("ctaLabel", "去回复"),
        "compactLeading" to active.optString("compactLeading", "等你拍板"),
        "compactTrailing" to active.optString("compactTrailing"),
        "questionCount" to active.optInt("questionCount", 0),
        "conversationId" to active.optString("conversationId"),
        "isDark" to IslandPrefs.isDark(this),
        "logoStyle" to IslandPrefs.logoStyle(this),
      )
      if (type == "event" && !MainActivity.isForeground) {
        IslandNotificationHelper.showOrUpdate(this, payload)
        if (Settings.canDrawOverlays(this)) {
          IslandOverlayService.show(this, payload, forceShow = false, startExpanded = true)
        }
      }
    }
  }

  private fun ensureKeeperChannel() {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if (manager.getNotificationChannel(KEEPER_CHANNEL_ID) != null) return
    val channel = NotificationChannel(
      KEEPER_CHANNEL_ID,
      "Antigravity 后台连接保活",
      NotificationManager.IMPORTANCE_MIN,
    ).apply {
      description = "保持与电脑端 Bridge 的 WebSocket 实时连接"
      setShowBadge(false)
    }
    manager.createNotificationChannel(channel)
  }

  private fun buildKeeperNotification(text: String): Notification {
    val openIntent = Intent(this, MainActivity::class.java).apply {
      flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
    }
    val pi = PendingIntent.getActivity(
      this,
      KEEPER_NOTIFICATION_ID,
      openIntent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      Notification.Builder(this, KEEPER_CHANNEL_ID)
    } else {
      @Suppress("DEPRECATION")
      Notification.Builder(this)
    }
    return builder
      .setSmallIcon(android.R.drawable.stat_notify_sync_noanim)
      .setContentTitle("Antigravity Island")
      .setContentText(text)
      .setContentIntent(pi)
      .setOngoing(true)
      .build()
  }

  private fun updateKeeperText(text: String) {
    mainHandler.post {
      val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
      manager.notify(KEEPER_NOTIFICATION_ID, buildKeeperNotification(text))
    }
  }

  override fun onDestroy() {
    stopListener()
    super.onDestroy()
  }

  companion object {
    const val ACTION_START = "com.juheng.antigravity_island.START_BG"
    const val ACTION_STOP = "com.juheng.antigravity_island.STOP_BG"
    private const val KEEPER_CHANNEL_ID = "antigravity_island_keeper"
    private const val KEEPER_NOTIFICATION_ID = 19528

    fun start(context: Context, wsUrl: String, token: String) {
      val intent = Intent(context, IslandForegroundService::class.java).apply {
        action = ACTION_START
        putExtra("wsUrl", wsUrl)
        putExtra("token", token)
      }
      try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
          context.startForegroundService(intent)
        } else {
          context.startService(intent)
        }
      } catch (_: Throwable) {
      }
    }

    fun stop(context: Context) {
      val intent = Intent(context, IslandForegroundService::class.java).apply {
        action = ACTION_STOP
      }
      try {
        context.startService(intent)
      } catch (_: Throwable) {
      }
    }
  }
}
