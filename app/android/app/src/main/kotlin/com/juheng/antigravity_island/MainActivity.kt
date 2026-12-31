package com.juheng.antigravity_island

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
  private var bridgePlugin: IslandBridgePlugin? = null
  private var pendingReplyLink: Pair<String, String>? = null

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val plugin = IslandBridgePlugin(this)
    plugin.attach(flutterEngine)
    bridgePlugin = plugin
    pendingReplyLink?.let { (eventId, conversationId) ->
      IslandBridgePlugin.notifyReplyDeepLink(eventId, conversationId)
      pendingReplyLink = null
    }
  }

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    captureReplyIntent(intent)
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    captureReplyIntent(intent)
  }

  override fun onResume() {
    super.onResume()
    isForeground = true
    // Always hide the floating overlay while the user is inside our app so it never overlaps the UI.
    IslandOverlayService.hideTemporarily(this)
  }

  override fun onPause() {
    isForeground = false
    super.onPause()
  }

  override fun onDestroy() {
    bridgePlugin?.dispose()
    bridgePlugin = null
    super.onDestroy()
  }

  private fun captureReplyIntent(intent: Intent?) {
    val data = intent?.data ?: return
    if (data.scheme != "agisland" || data.host != "reply") return
    val eventId = data.getQueryParameter("eventId") ?: ""
    val conversationId = data.getQueryParameter("conversationId") ?: ""
    if (bridgePlugin != null) {
      IslandBridgePlugin.notifyReplyDeepLink(eventId, conversationId)
    } else {
      pendingReplyLink = Pair(eventId, conversationId)
    }
  }

  companion object {
    @Volatile var isForeground: Boolean = false
  }
}
