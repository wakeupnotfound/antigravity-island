package com.juheng.antigravity_island

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build

/**
 * Posts standard high-priority Heads-Up notifications and opts into Android 16+ (API 36)
 * Live Updates promotion when available (no custom RemoteViews so system promotion rules
 * are respected).
 */
object IslandNotificationHelper {
  const val CHANNEL_ID = "antigravity_island_alerts"
  const val NOTIFICATION_ID = 19527

  fun ensureChannel(context: Context) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if (manager.getNotificationChannel(CHANNEL_ID) != null) return

    val channel = NotificationChannel(
      CHANNEL_ID,
      "Antigravity 待确认与任务提醒",
      NotificationManager.IMPORTANCE_HIGH,
    ).apply {
      description = "接收 ask_question 待确认题目及 Stop 任务完成/异常通知"
      enableVibration(true)
      enableLights(true)
      lightColor = Color.parseColor("#D4D8DF")
      lockscreenVisibility = Notification.VISIBILITY_PRIVATE
    }
    manager.createNotificationChannel(channel)
  }

  fun showOrUpdate(context: Context, payload: Map<String, Any?>) {
    ensureChannel(context)
    val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    val eventId = payload["id"]?.toString() ?: ""
    val kind = payload["kind"]?.toString() ?: "pending"
    val title = payload["title"]?.toString() ?: "Antigravity 通知"
    val headline = payload["headline"]?.toString() ?: ""
    val badgeText = payload["badgeText"]?.toString() ?: ""
    val ctaLabel = payload["ctaLabel"]?.toString() ?: "去回复"
    val compactLeading = payload["compactLeading"]?.toString() ?: "等你拍板"
    val conversationId = payload["conversationId"]?.toString() ?: ""

    val replyIntent = Intent(
      Intent.ACTION_VIEW,
      Uri.parse("agisland://reply?eventId=${Uri.encode(eventId)}&conversationId=${Uri.encode(conversationId)}"),
      context,
      MainActivity::class.java,
    ).apply {
      flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
    }
    val pendingIntent = PendingIntent.getActivity(
      context,
      NOTIFICATION_ID,
      replyIntent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    val bodyText = if (badgeText.isNotEmpty()) "$headline  $badgeText" else headline
    val accent = when (kind) {
      "completed", "resolved" -> Color.parseColor("#52B8A6")
      "error" -> Color.parseColor("#D9726C")
      "canceled" -> Color.parseColor("#8C929C")
      else -> Color.parseColor("#D4A359")
    }

    val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      Notification.Builder(context, CHANNEL_ID)
    } else {
      @Suppress("DEPRECATION")
      Notification.Builder(context)
    }

    builder
      .setSmallIcon(android.R.drawable.ic_dialog_info)
      .setContentTitle(title)
      .setContentText(bodyText)
      .setColor(accent)
      .setColorized(false)
      .setContentIntent(pendingIntent)
      .setAutoCancel(kind != "pending")
      .setOngoing(kind == "pending")
      .setCategory(Notification.CATEGORY_STATUS)
      .setVisibility(Notification.VISIBILITY_PRIVATE)
      .addAction(
        Notification.Action.Builder(null, ctaLabel, pendingIntent).build(),
      )

    if (Build.VERSION.SDK_INT >= 36 && kind == "pending") {
      // Android 16+ Live Updates (ProgressStyle + status bar chip promotion).
      // setOngoing(true) above sets FLAG_ONGOING_EVENT without calling hidden APIs.
      try {
        val progressStyleClass = Class.forName("android.app.Notification\$ProgressStyle")
        val progressStyle = progressStyleClass.getDeclaredConstructor().newInstance()
        progressStyleClass
          .getMethod("setStyledByProgress", Boolean::class.javaPrimitiveType)
          .invoke(progressStyle, false)
        progressStyleClass
          .getMethod("setProgress", Int::class.javaPrimitiveType)
          .invoke(progressStyle, 0)
        builder.javaClass
          .getMethod("setStyle", Notification.Style::class.java)
          .invoke(builder, progressStyle)
        builder.javaClass
          .getMethod("setShortCriticalText", CharSequence::class.java)
          .invoke(builder, compactLeading.take(12))
        builder.javaClass
          .getMethod("setRequestPromotedOngoing", Boolean::class.javaPrimitiveType)
          .invoke(builder, true)
      } catch (_: Throwable) {
        // Fallback gracefully if running on older compileSdk or OEM skin.
      }
    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      builder.setStyle(Notification.BigTextStyle().bigText(bodyText))
    }

    manager.notify(NOTIFICATION_ID, builder.build())
  }

  fun cancel(context: Context) {
    val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    manager.cancel(NOTIFICATION_ID)
  }
}
