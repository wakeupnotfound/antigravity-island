package com.juheng.antigravity_island

import android.content.Context
import android.content.SharedPreferences

/**
 * Lightweight native preferences shared by Flutter UI, IslandForegroundService,
 * and IslandOverlayService so connection config and cutout alignment persist across restarts.
 */
object IslandPrefs {
  private const val FILE_NAME = "antigravity_island_prefs"

  private fun prefs(context: Context): SharedPreferences =
    context.applicationContext.getSharedPreferences(FILE_NAME, Context.MODE_PRIVATE)

  fun save(context: Context, values: Map<String, Any?>) {
    prefs(context).edit().apply {
      values["wsUrl"]?.toString()?.let { putString("wsUrl", it) }
      values["token"]?.toString()?.let { putString("token", it) }
      values["colorScheme"]?.toString()?.let { putString("colorScheme", it) }
      values["logoStyle"]?.toString()?.let { putString("logoStyle", it) }
      (values["pillTopOffsetDp"] as? Number)?.toFloat()?.let { putFloat("pillTopOffsetDp", it) }
      (values["cutoutGapDp"] as? Number)?.toFloat()?.let { putFloat("cutoutGapDp", it) }
      (values["cardTopMarginDp"] as? Number)?.toFloat()?.let { putFloat("cardTopMarginDp", it) }
      (values["backgroundEnabled"] as? Boolean)?.let { putBoolean("backgroundEnabled", it) }
      (values["isDark"] as? Boolean)?.let { putBoolean("isDark", it) }
      apply()
    }
  }

  fun loadAll(context: Context): Map<String, Any?> {
    val p = prefs(context)
    return mapOf(
      "wsUrl" to (p.getString("wsUrl", "") ?: ""),
      "token" to (p.getString("token", "") ?: ""),
      "colorScheme" to (p.getString("colorScheme", "system") ?: "system"),
      "logoStyle" to (p.getString("logoStyle", "fullColor") ?: "fullColor"),
      "pillTopOffsetDp" to p.getFloat("pillTopOffsetDp", 0f).toDouble(),
      "cutoutGapDp" to p.getFloat("cutoutGapDp", 34f).toDouble(),
      "cardTopMarginDp" to p.getFloat("cardTopMarginDp", 8f).toDouble(),
      "backgroundEnabled" to p.getBoolean("backgroundEnabled", true),
      "isDark" to p.getBoolean("isDark", true),
    )
  }

  fun wsUrl(context: Context): String = prefs(context).getString("wsUrl", "") ?: ""
  fun token(context: Context): String = prefs(context).getString("token", "") ?: ""
  fun logoStyle(context: Context): String = prefs(context).getString("logoStyle", "fullColor") ?: "fullColor"
  fun isDark(context: Context): Boolean = prefs(context).getBoolean("isDark", true)
  fun backgroundEnabled(context: Context): Boolean = prefs(context).getBoolean("backgroundEnabled", true)
  fun pillTopOffsetDp(context: Context): Float = prefs(context).getFloat("pillTopOffsetDp", 0f)
  fun cutoutGapDp(context: Context): Float = prefs(context).getFloat("cutoutGapDp", 34f)
  fun cardTopMarginDp(context: Context): Float = prefs(context).getFloat("cardTopMarginDp", 8f)
}
