package com.juheng.antigravity_island

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter MethodChannel handler connecting Dart UI events to Android floating overlay,
 * persistent preferences, HyperOS permission shortcuts, and background WebSocket listener.
 */
class IslandBridgePlugin(
  private val activity: Activity,
) : MethodChannel.MethodCallHandler {

  private var channel: MethodChannel? = null
  private val mainHandler = Handler(Looper.getMainLooper())

  fun attach(flutterEngine: FlutterEngine) {
    val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
    ch.setMethodCallHandler(this)
    channel = ch
    activeChannel = ch
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "getCapabilities" -> {
        val mfr = Build.MANUFACTURER.lowercase()
        val isXiaomi = mfr.contains("xiaomi") || mfr.contains("redmi") || mfr.contains("poco")
        result.success(
          mapOf(
            "platform" to "android",
            "supportsDynamicIsland" to (Build.VERSION.SDK_INT >= 36),
            "supportsFloatingOverlay" to true,
            "overlayGranted" to Settings.canDrawOverlays(activity),
            "liveActivitiesEnabled" to true,
            "isXiaomiHyperOS" to isXiaomi,
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
          ),
        )
      }

      "requestOverlayPermission" -> {
        if (Settings.canDrawOverlays(activity)) {
          result.success(true)
        } else {
          val intent = Intent(
            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
            Uri.parse("package:${activity.packageName}"),
          )
          activity.startActivity(intent)
          result.success(false)
        }
      }

      "openHyperOsPermissions" -> {
        val opened = try {
          val intent = Intent("miui.intent.action.APP_PERM_EDITOR").apply {
            setClassName(
              "com.miui.securitycenter",
              "com.miui.permcenter.permissions.PermissionsEditorActivity",
            )
            putExtra("extra_pkgname", activity.packageName)
          }
          activity.startActivity(intent)
          true
        } catch (_: Throwable) {
          try {
            val fallback = Intent(
              Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
              Uri.parse("package:${activity.packageName}"),
            )
            activity.startActivity(fallback)
            true
          } catch (_: Throwable) {
            false
          }
        }
        result.success(opened)
      }

      "requestNotificationPermission" -> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
          val granted =
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
              PackageManager.PERMISSION_GRANTED
          if (!granted) {
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 9527)
          }
          result.success(granted)
        } else {
          result.success(true)
        }
      }

      "saveSettings" -> {
        @Suppress("UNCHECKED_CAST")
        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
        IslandPrefs.save(activity, args)
        result.success(true)
      }

      "loadSettings" -> {
        result.success(IslandPrefs.loadAll(activity))
      }

      "startBackgroundService" -> {
        @Suppress("UNCHECKED_CAST")
        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
        val wsUrl = args["wsUrl"]?.toString() ?: IslandPrefs.wsUrl(activity)
        val token = args["token"]?.toString() ?: IslandPrefs.token(activity)
        IslandPrefs.save(activity, mapOf("wsUrl" to wsUrl, "token" to token))
        IslandForegroundService.start(activity, wsUrl, token)
        result.success(true)
      }

      "stopBackgroundService" -> {
        IslandForegroundService.stop(activity)
        result.success(true)
      }

      "showEvent" -> {
        @Suppress("UNCHECKED_CAST")
        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
        // Only post native overlay when user has left the app, preventing overlap with in-app UI.
        if (!MainActivity.isForeground) {
          IslandNotificationHelper.showOrUpdate(activity, args)
          if (Settings.canDrawOverlays(activity)) {
            IslandOverlayService.show(activity, args, forceShow = false, startExpanded = true)
          }
        }
        result.success(null)
      }

      "previewOnHome" -> {
        @Suppress("UNCHECKED_CAST")
        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
        val startExpanded = args["startExpanded"] as? Boolean ?: false
        if (!Settings.canDrawOverlays(activity)) {
          val intent = Intent(
            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
            Uri.parse("package:${activity.packageName}"),
          )
          activity.startActivity(intent)
          result.success(false)
          return
        }
        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
          addCategory(Intent.CATEGORY_HOME)
          flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        activity.startActivity(homeIntent)
        mainHandler.postDelayed({
          IslandOverlayService.show(
            activity.applicationContext,
            args,
            forceShow = true,
            startExpanded = startExpanded,
          )
        }, 450)
        result.success(true)
      }

      "dismiss" -> {
        IslandNotificationHelper.cancel(activity)
        IslandOverlayService.dismiss(activity)
        result.success(null)
      }

      "getPushToken" -> {
        // Reserved: wire FirebaseMessaging.getInstance().token after adding google-services.json.
        result.success(null)
      }

      else -> result.notImplemented()
    }
  }

  fun dispose() {
    if (activeChannel === channel) activeChannel = null
    channel = null
  }

  companion object {
    const val CHANNEL_NAME = "com.juheng.antigravity_island/native"
    @Volatile private var activeChannel: MethodChannel? = null

    fun notifyReplyDeepLink(eventId: String, conversationId: String) {
      Handler(Looper.getMainLooper()).post {
        activeChannel?.invokeMethod(
          "onReplyDeepLink",
          mapOf("eventId" to eventId, "conversationId" to conversationId),
        )
      }
    }

    fun notifyDismissed(eventId: String) {
      Handler(Looper.getMainLooper()).post {
        activeChannel?.invokeMethod("onOverlayDismissed", mapOf("eventId" to eventId))
      }
    }
  }
}
