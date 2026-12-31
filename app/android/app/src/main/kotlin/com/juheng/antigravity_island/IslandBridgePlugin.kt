package com.juheng.antigravity_island

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter MethodChannel handler connecting Dart UI events to Android floating overlay
 * and Android 16+ Live Updates notifications.
 */
class IslandBridgePlugin(
  private val activity: Activity,
) : MethodChannel.MethodCallHandler {

  fun attach(flutterEngine: FlutterEngine) {
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
      .setMethodCallHandler(this)
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "getCapabilities" -> {
        result.success(
          mapOf(
            "platform" to "android",
            "supportsDynamicIsland" to (Build.VERSION.SDK_INT >= 36),
            "supportsFloatingOverlay" to true,
            "overlayGranted" to Settings.canDrawOverlays(activity),
            "liveActivitiesEnabled" to true,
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

      "showEvent" -> {
        @Suppress("UNCHECKED_CAST")
        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
        IslandNotificationHelper.showOrUpdate(activity, args)
        if (Settings.canDrawOverlays(activity)) {
          IslandOverlayService.show(activity, args)
        }
        result.success(null)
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

  companion object {
    const val CHANNEL_NAME = "com.juheng.antigravity_island/native"
  }
}
