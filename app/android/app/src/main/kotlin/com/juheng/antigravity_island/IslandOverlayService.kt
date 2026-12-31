package com.juheng.antigravity_island

import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs

/**
 * Cutout-aware floating overlay modeled for centered punch-hole Android phones (e.g., Redmi K80):
 * - Compact Pill: pure black capsule straddling the camera cutout (`LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS`)
 *   with Antigravity mark on the left and count badge on the right, leaving the center lens gap clear.
 * - Expanded Card: Vitra silver-glass card placed cleanly BELOW the status bar / cutout so it never
 *   overlaps the clock, 5G indicator, or battery badge.
 *
 * Also avoids drawing over MainActivity itself unless the caller explicitly forces a test preview.
 */
class IslandOverlayService : Service() {
  private var windowManager: WindowManager? = null
  private var pillView: View? = null
  private var cardView: View? = null
  private var currentPayload: OverlayPayload? = null
  private var isExpanded = false

  override fun onBind(intent: Intent?): IBinder? = null

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    when (intent?.action) {
      ACTION_DISMISS -> {
        removeAllViews()
        currentPayload = null
        stopSelf()
        return START_NOT_STICKY
      }
      ACTION_HIDE_TEMP -> {
        removeAllViews()
        return START_NOT_STICKY
      }
    }

    if (!Settings.canDrawOverlays(this)) {
      stopSelf()
      return START_NOT_STICKY
    }

    val forceShow = intent?.getBooleanExtra("forceShow", false) ?: false
    if (MainActivity.isForeground && !forceShow) {
      // Never cover our own app's in-app card & pill.
      removeAllViews()
      return START_NOT_STICKY
    }

    val payload = OverlayPayload(
      id = intent?.getStringExtra("id") ?: "",
      kind = intent?.getStringExtra("kind") ?: "pending",
      project = intent?.getStringExtra("project") ?: "Antigravity",
      headline = intent?.getStringExtra("headline") ?: "",
      badgeText = intent?.getStringExtra("badgeText") ?: "",
      ctaLabel = intent?.getStringExtra("ctaLabel") ?: "去回复",
      compactLeading = intent?.getStringExtra("compactLeading") ?: "等你拍板",
      compactTrailing = intent?.getStringExtra("compactTrailing") ?: "",
      questionCount = intent?.getIntExtra("questionCount", 0) ?: 0,
      conversationId = intent?.getStringExtra("conversationId") ?: "",
      isDark = intent?.getBooleanExtra("isDark", IslandPrefs.isDark(this)) ?: true,
      logoStyle = intent?.getStringExtra("logoStyle") ?: IslandPrefs.logoStyle(this),
    )

    val startExpanded = intent?.getBooleanExtra("startExpanded", true) ?: true
    currentPayload = payload
    isExpanded = startExpanded
    renderCurrent()
    return START_NOT_STICKY
  }

  private fun dp(value: Float): Int = TypedValue.applyDimension(
    TypedValue.COMPLEX_UNIT_DIP,
    value,
    resources.displayMetrics,
  ).toInt()

  private fun statusBarHeightPx(): Int {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
      val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
      val metrics = wm.currentWindowMetrics
      val insets = metrics.windowInsets.getInsetsIgnoringVisibility(
        WindowInsets.Type.statusBars() or WindowInsets.Type.displayCutout(),
      )
      if (insets.top > 0) return insets.top
    }
    val resId = resources.getIdentifier("status_bar_height", "dimen", "android")
    return if (resId > 0) resources.getDimensionPixelSize(resId) else dp(38f)
  }

  private fun renderCurrent() {
    val payload = currentPayload ?: return
    removeAllViews()
    val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
    windowManager = wm

    val safeTop = statusBarHeightPx()
    val pillOffset = dp(IslandPrefs.pillTopOffsetDp(this))
    val cutoutGap = dp(IslandPrefs.cutoutGapDp(this).coerceIn(22f, 84f))
    val cardTop = safeTop + dp(IslandPrefs.cardTopMarginDp(this).coerceIn(2f, 40f))

    // 1. Compact punch-hole pill straddling the centered front camera cutout
    val pill = buildCutoutPill(payload, safeTop, cutoutGap)
    val pillParams = makeParams(
      width = WindowManager.LayoutParams.WRAP_CONTENT,
      height = WindowManager.LayoutParams.WRAP_CONTENT,
      yOffset = pillOffset,
      allowCutout = true,
    )
    pillView = pill
    wm.addView(pill, pillParams)

    // 2. Expanded Vitra silver-glass card positioned cleanly BELOW the status bar
    if (isExpanded) {
      val card = buildExpandedCard(payload)
      val cardParams = makeParams(
        width = WindowManager.LayoutParams.MATCH_PARENT,
        height = WindowManager.LayoutParams.WRAP_CONTENT,
        yOffset = cardTop,
        allowCutout = false,
      )
      cardView = card
      wm.addView(card, cardParams)
    }
  }

  private fun makeParams(
    width: Int,
    height: Int,
    yOffset: Int,
    allowCutout: Boolean,
  ): WindowManager.LayoutParams {
    val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
    } else {
      @Suppress("DEPRECATION")
      WindowManager.LayoutParams.TYPE_PHONE
    }
    var flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
      WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
      WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
    if (allowCutout) {
      flags = flags or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
    }

    return WindowManager.LayoutParams(
      width,
      height,
      type,
      flags,
      PixelFormat.TRANSLUCENT,
    ).apply {
      gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
      y = yOffset
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
      } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
      }
    }
  }

  /**
   * Builds a sleek obsidian capsule centered on the camera punch-hole:
   * [ Antigravity icon ]  <-- camera cutout gap -->  [ 共2题 / 状态 ]
   * Tapping toggles the expanded card cleanly underneath the status bar.
   */
  private fun buildCutoutPill(
    payload: OverlayPayload,
    safeTop: Int,
    cutoutGapPx: Int,
  ): View {
    val pillHeight = (safeTop - dp(8f)).coerceIn(dp(26f), dp(34f))
    val wrapper = FrameLayout(this).apply {
      val padTop = ((safeTop - pillHeight) / 2).coerceAtLeast(dp(4f))
      setPadding(0, padTop, 0, dp(2f))
    }

    val pill = LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
      setPadding(dp(8f), 0, dp(10f), 0)
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = (pillHeight / 2f)
        setColor(Color.parseColor("#FF050608"))
        setStroke(dp(1f).coerceAtLeast(1), Color.parseColor("#3DFFFFFF"))
      }
      setOnClickListener {
        isExpanded = !isExpanded
        renderCurrent()
      }
    }

    // Left wing: Antigravity arch glyph + tiny status dot
    val leftWing = FrameLayout(this)
    leftWing.addView(
      AntigravityArchView(this, payload.logoStyle, true),
      FrameLayout.LayoutParams(dp(16f), dp(16f), Gravity.CENTER),
    )
    pill.addView(leftWing, LinearLayout.LayoutParams(dp(24f), pillHeight))

    // Center transparent/black gap straddling the physical punch-hole lens
    pill.addView(View(this), LinearLayout.LayoutParams(cutoutGapPx, pillHeight))

    // Right wing: concise badge (`共2题`, `已完成`, `需处理`)
    val rightText = when {
      payload.compactTrailing.isNotEmpty() -> payload.compactTrailing
      payload.badgeText.isNotEmpty() -> payload.badgeText
      payload.kind == "completed" -> "已完成"
      payload.kind == "error" -> "异常"
      else -> "查看"
    }
    val rightLabel = TextView(this).apply {
      text = rightText.take(4)
      setTextColor(mutedDotColor(payload.kind, true))
      textSize = 11.5f
      typeface = Typeface.DEFAULT_BOLD
      maxLines = 1
      gravity = Gravity.CENTER
      ellipsize = TextUtils.TruncateAt.END
    }
    pill.addView(
      rightLabel,
      LinearLayout.LayoutParams(
        LinearLayout.LayoutParams.WRAP_CONTENT,
        LinearLayout.LayoutParams.WRAP_CONTENT,
      ),
    )

    wrapper.addView(
      pill,
      FrameLayout.LayoutParams(
        FrameLayout.LayoutParams.WRAP_CONTENT,
        pillHeight,
        Gravity.CENTER_HORIZONTAL,
      ),
    )
    return wrapper
  }

  private fun buildExpandedCard(payload: OverlayPayload): View {
    val isDark = payload.isDark
    val inkPrimary = if (isDark) Color.parseColor("#F6F5F2") else Color.parseColor("#0E1014")
    val inkMuted = if (isDark) Color.parseColor("#A0A0A4") else Color.parseColor("#6B7280")
    val borderHairline = if (isDark) Color.parseColor("#2EFFFFFF") else Color.parseColor("#1F0D0D0D")
    val dotColor = mutedDotColor(payload.kind, isDark)

    val container = FrameLayout(this).apply {
      setPadding(dp(12f), 0, dp(12f), dp(8f))
    }

    val cardFrame = VitraGlassCardFrame(this, isDark).apply {
      setPadding(dp(18f), dp(16f), dp(18f), dp(14f))
    }

    val cardContent = LinearLayout(this).apply {
      orientation = LinearLayout.VERTICAL
    }

    // Header row: icon tile + title/subtitle + status pill
    val headerRow = LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
    }

    val iconTile = FrameLayout(this).apply {
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = dp(9f).toFloat()
        setColor(if (isDark) Color.parseColor("#060709") else Color.WHITE)
        setStroke(
          dp(1f).coerceAtLeast(1),
          if (isDark) Color.parseColor("#2BFFFFFF") else Color.parseColor("#14000000"),
        )
      }
    }
    iconTile.addView(
      AntigravityArchView(this, payload.logoStyle, isDark),
      FrameLayout.LayoutParams(dp(24f), dp(24f), Gravity.CENTER),
    )
    headerRow.addView(iconTile, LinearLayout.LayoutParams(dp(34f), dp(34f)))

    val titleStack = LinearLayout(this).apply {
      orientation = LinearLayout.VERTICAL
      setPadding(dp(11f), 0, dp(8f), 0)
    }
    titleStack.addView(
      TextView(this).apply {
        text = "Antigravity"
        setTextColor(inkPrimary)
        textSize = 13.5f
        typeface = Typeface.DEFAULT_BOLD
      },
    )
    titleStack.addView(
      TextView(this).apply {
        text = subtitleFor(payload.kind)
        setTextColor(inkMuted)
        textSize = 11.5f
        maxLines = 1
        ellipsize = TextUtils.TruncateAt.END
      },
    )
    headerRow.addView(titleStack, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))

    val statusPill = LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
      setPadding(dp(9f), dp(4f), dp(9f), dp(4f))
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = dp(999f).toFloat()
        setColor(if (isDark) Color.parseColor("#16FFFFFF") else Color.parseColor("#B0FFFFFF"))
        setStroke(dp(1f).coerceAtLeast(1), borderHairline)
      }
    }
    statusPill.addView(
      View(this).apply {
        background = GradientDrawable().apply {
          shape = GradientDrawable.OVAL
          setColor(dotColor)
        }
      },
      LinearLayout.LayoutParams(dp(6f), dp(6f)),
    )
    statusPill.addView(
      TextView(this).apply {
        text = statusPillText(payload)
        setTextColor(inkPrimary)
        textSize = 11f
        setPadding(dp(6f), 0, 0, 0)
      },
    )
    headerRow.addView(statusPill)
    cardContent.addView(headerRow)

    // Fading 1px hairline divider
    val divider = View(this).apply {
      background = GradientDrawable(
        GradientDrawable.Orientation.LEFT_RIGHT,
        if (isDark) {
          intArrayOf(Color.parseColor("#47FFFFFF"), Color.parseColor("#14FFFFFF"))
        } else {
          intArrayOf(Color.parseColor("#280D0D0D"), Color.parseColor("#0A0D0D0D"))
        },
      )
    }
    cardContent.addView(
      divider,
      LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(1f).coerceAtLeast(1)).apply {
        topMargin = dp(12f)
        bottomMargin = dp(12f)
      },
    )

    // Headline + metadata
    cardContent.addView(
      TextView(this).apply {
        text = payload.headline
        setTextColor(inkPrimary)
        textSize = 16f
        typeface = Typeface.DEFAULT_BOLD
        maxLines = 2
        ellipsize = TextUtils.TruncateAt.END
      },
    )
    val metaText = if (payload.kind == "pending" && payload.questionCount > 0) {
      "${payload.project} · 共 ${payload.questionCount} 题"
    } else {
      payload.project
    }
    cardContent.addView(
      TextView(this).apply {
        text = metaText
        setTextColor(inkMuted)
        textSize = 11.5f
        typeface = Typeface.MONOSPACE
        setPadding(0, dp(5f), 0, dp(13f))
      },
    )

    // Footer: 收起 (collapses to punch-hole pill) + 忽略 + 去回复
    val footerRow = LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
    }

    val collapseBtn = TextView(this).apply {
      text = "收起"
      setTextColor(if (isDark) Color.parseColor("#F0EFEA") else Color.parseColor("#181A1F"))
      textSize = 12.5f
      gravity = Gravity.CENTER
      setPadding(dp(14f), 0, dp(14f), 0)
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = dp(999f).toFloat()
        setColor(if (isDark) Color.parseColor("#80090A0D") else Color.parseColor("#99FFFFFF"))
        setStroke(dp(1f).coerceAtLeast(1), borderHairline)
      }
      setOnClickListener {
        isExpanded = false
        renderCurrent()
      }
    }
    footerRow.addView(collapseBtn, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, dp(40f)))

    val dismissBtn = TextView(this).apply {
      text = "忽略"
      setTextColor(if (isDark) Color.parseColor("#D0CFCB") else Color.parseColor("#4B5563"))
      textSize = 12.5f
      gravity = Gravity.CENTER
      setPadding(dp(14f), 0, dp(14f), 0)
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = dp(999f).toFloat()
        setColor(if (isDark) Color.parseColor("#55090A0D") else Color.parseColor("#66FFFFFF"))
        setStroke(dp(1f).coerceAtLeast(1), borderHairline)
      }
      setOnClickListener {
        IslandNotificationHelper.cancel(this@IslandOverlayService)
        IslandBridgePlugin.notifyDismissed(payload.id)
        removeAllViews()
        currentPayload = null
        stopSelf()
      }
    }
    footerRow.addView(
      dismissBtn,
      LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, dp(40f)).apply {
        leftMargin = dp(6f)
      },
    )

    val ctaContainer = LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
      setPadding(dp(14f), 0, dp(5f), 0)
      background = GradientDrawable(
        GradientDrawable.Orientation.TOP_BOTTOM,
        if (isDark) {
          intArrayOf(Color.WHITE, Color.parseColor("#E5E3DD"))
        } else {
          intArrayOf(Color.parseColor("#181A1F"), Color.parseColor("#0C0D10"))
        },
      ).apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = dp(999f).toFloat()
      }
      setOnClickListener {
        val launch = Intent(
          Intent.ACTION_VIEW,
          Uri.parse(
            "agisland://reply?eventId=${Uri.encode(payload.id)}&conversationId=${Uri.encode(payload.conversationId)}",
          ),
          this@IslandOverlayService,
          MainActivity::class.java,
        ).apply {
          flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        startActivity(launch)
        removeAllViews()
        stopSelf()
      }
    }
    ctaContainer.addView(
      TextView(this).apply {
        text = payload.ctaLabel
        setTextColor(if (isDark) Color.parseColor("#0D0D0D") else Color.parseColor("#F6F5F2"))
        textSize = 13f
        typeface = Typeface.DEFAULT_BOLD
        gravity = Gravity.CENTER
      },
      LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f),
    )
    ctaContainer.addView(
      TextView(this).apply {
        text = "→"
        setTextColor(if (isDark) Color.parseColor("#F6F5F2") else Color.parseColor("#0E1014"))
        textSize = 13.5f
        typeface = Typeface.DEFAULT_BOLD
        gravity = Gravity.CENTER
        background = GradientDrawable().apply {
          shape = GradientDrawable.OVAL
          setColor(if (isDark) Color.parseColor("#0D0D0D") else Color.parseColor("#F6F5F2"))
        }
      },
      LinearLayout.LayoutParams(dp(30f), dp(30f)),
    )
    footerRow.addView(
      ctaContainer,
      LinearLayout.LayoutParams(0, dp(40f), 1f).apply { leftMargin = dp(8f) },
    )

    cardContent.addView(footerRow)
    cardFrame.addView(cardContent)
    container.addView(
      cardFrame,
      FrameLayout.LayoutParams(
        FrameLayout.LayoutParams.MATCH_PARENT,
        FrameLayout.LayoutParams.WRAP_CONTENT,
      ),
    )

    // Swipe up to collapse card into the punch-hole capsule
    var downY = 0f
    container.setOnTouchListener { _, event ->
      when (event.actionMasked) {
        MotionEvent.ACTION_DOWN -> {
          downY = event.rawY
          false
        }
        MotionEvent.ACTION_UP -> {
          if (downY - event.rawY > dp(36f) && abs(downY - event.rawY) > dp(24f)) {
            isExpanded = false
            renderCurrent()
            true
          } else {
            false
          }
        }
        else -> false
      }
    }

    return container
  }

  private fun removeAllViews() {
    pillView?.let {
      try {
        windowManager?.removeView(it)
      } catch (_: Throwable) {
      }
    }
    cardView?.let {
      try {
        windowManager?.removeView(it)
      } catch (_: Throwable) {
      }
    }
    pillView = null
    cardView = null
  }

  override fun onDestroy() {
    removeAllViews()
    super.onDestroy()
  }

  private fun mutedDotColor(kind: String, isDark: Boolean): Int = when (kind) {
    "completed", "resolved" -> Color.parseColor(if (isDark) "#52B8A6" else "#1D8C7B")
    "error" -> Color.parseColor(if (isDark) "#D9726C" else "#C24F48")
    "canceled" -> Color.parseColor(if (isDark) "#8C929C" else "#6B7280")
    else -> Color.parseColor(if (isDark) "#D4A359" else "#B4802E")
  }

  private fun subtitleFor(kind: String): String = when (kind) {
    "completed", "resolved" -> "本轮执行已结束"
    "error" -> "执行异常停止"
    "canceled" -> "已由用户取消"
    else -> "等待你拍板确认"
  }

  private fun statusPillText(payload: OverlayPayload): String = when (payload.kind) {
    "completed", "resolved" -> "已完成"
    "error" -> "需处理"
    "canceled" -> "已中断"
    else -> "${payload.questionCount.coerceAtLeast(1)} 项待确认"
  }

  private data class OverlayPayload(
    val id: String,
    val kind: String,
    val project: String,
    val headline: String,
    val badgeText: String,
    val ctaLabel: String,
    val compactLeading: String,
    val compactTrailing: String,
    val questionCount: Int,
    val conversationId: String,
    val isDark: Boolean,
    val logoStyle: String,
  )

  private class AntigravityArchView(
    context: Context,
    private val logoStyle: String,
    private val isDark: Boolean,
  ) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val path = Path()

    override fun onDraw(canvas: Canvas) {
      val w = width.toFloat()
      val h = height.toFloat()
      path.reset()
      path.moveTo(w * 0.50f, h * 0.11f)
      path.cubicTo(w * 0.62f, h * 0.11f, w * 0.69f, h * 0.34f, w * 0.76f, h * 0.58f)
      path.cubicTo(w * 0.80f, h * 0.70f, w * 0.88f, h * 0.78f, w * 0.86f, h * 0.84f)
      path.cubicTo(w * 0.83f, h * 0.90f, w * 0.74f, h * 0.86f, w * 0.69f, h * 0.78f)
      path.cubicTo(w * 0.63f, h * 0.69f, w * 0.59f, h * 0.59f, w * 0.50f, h * 0.59f)
      path.cubicTo(w * 0.41f, h * 0.59f, w * 0.37f, h * 0.69f, w * 0.31f, h * 0.78f)
      path.cubicTo(w * 0.26f, h * 0.86f, w * 0.17f, h * 0.90f, w * 0.14f, h * 0.84f)
      path.cubicTo(w * 0.12f, h * 0.78f, w * 0.20f, h * 0.70f, w * 0.24f, h * 0.58f)
      path.cubicTo(w * 0.31f, h * 0.34f, w * 0.38f, h * 0.11f, w * 0.50f, h * 0.11f)
      path.close()

      paint.shader = when (logoStyle) {
        "zenith" -> LinearGradient(
          0f,
          0f,
          0f,
          h,
          intArrayOf(Color.parseColor("#EAF4FF"), Color.parseColor("#7CB8FF"), Color.parseColor("#3378FF")),
          floatArrayOf(0f, 0.38f, 1f),
          Shader.TileMode.CLAMP,
        )
        "graphite" -> LinearGradient(
          0f,
          0f,
          0f,
          h,
          if (isDark) {
            intArrayOf(Color.parseColor("#F3F4F6"), Color.parseColor("#AEB4BE"), Color.parseColor("#5A616C"))
          } else {
            intArrayOf(Color.parseColor("#D1D5DB"), Color.parseColor("#8B929E"), Color.parseColor("#474C56"))
          },
          floatArrayOf(0f, 0.42f, 1f),
          Shader.TileMode.CLAMP,
        )
        else -> LinearGradient(
          0f,
          0f,
          w,
          h,
          intArrayOf(Color.parseColor("#F5B727"), Color.parseColor("#4CD37B"), Color.parseColor("#3976FF")),
          floatArrayOf(0f, 0.46f, 1f),
          Shader.TileMode.CLAMP,
        )
      }
      canvas.drawPath(path, paint)
    }
  }

  private class VitraGlassCardFrame(context: Context, private val isDark: Boolean) : FrameLayout(context) {
    private val density = resources.displayMetrics.density
    private val radius = 24f * density
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val sheenPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
      style = Paint.Style.STROKE
      strokeWidth = 1.25f * density
    }

    init {
      setWillNotDraw(false)
    }

    override fun onDraw(canvas: Canvas) {
      val inset = 1.5f * density
      val rect = RectF(inset, inset, width - inset, height - inset)

      fillPaint.color = if (isDark) Color.parseColor("#DC111317") else Color.parseColor("#ECFFFFFF")
      canvas.drawRoundRect(rect, radius, radius, fillPaint)

      sheenPaint.shader = LinearGradient(
        rect.left,
        rect.top,
        rect.right,
        rect.bottom,
        if (isDark) {
          intArrayOf(
            Color.parseColor("#2EFFFFFF"),
            Color.parseColor("#0DFFFFFF"),
            Color.parseColor("#05FFFFFF"),
            Color.parseColor("#1AFFFFFF"),
          )
        } else {
          intArrayOf(
            Color.parseColor("#D8FFFFFF"),
            Color.parseColor("#99FFFFFF"),
            Color.parseColor("#88FFFFFF"),
            Color.parseColor("#C2FFFFFF"),
          )
        },
        floatArrayOf(0f, 0.34f, 0.65f, 1f),
        Shader.TileMode.CLAMP,
      )
      canvas.drawRoundRect(rect, radius, radius, sheenPaint)

      rimPaint.shader = LinearGradient(
        rect.left,
        rect.top,
        rect.right,
        rect.bottom,
        if (isDark) {
          intArrayOf(
            Color.parseColor("#B8FFFFFF"),
            Color.parseColor("#33FFFFFF"),
            Color.parseColor("#1AFFFFFF"),
            Color.parseColor("#88D4D8DF"),
          )
        } else {
          intArrayOf(
            Color.parseColor("#FFFFFFFF"),
            Color.parseColor("#3394A3B8"),
            Color.parseColor("#1F0D0D0D"),
            Color.parseColor("#6664748B"),
          )
        },
        floatArrayOf(0f, 0.3f, 0.65f, 1f),
        Shader.TileMode.CLAMP,
      )
      canvas.drawRoundRect(rect, radius, radius, rimPaint)

      super.onDraw(canvas)
    }
  }

  companion object {
    const val ACTION_SHOW = "com.juheng.antigravity_island.SHOW_OVERLAY"
    const val ACTION_DISMISS = "com.juheng.antigravity_island.DISMISS_OVERLAY"
    const val ACTION_HIDE_TEMP = "com.juheng.antigravity_island.HIDE_OVERLAY_TEMP"

    fun show(
      context: Context,
      payload: Map<String, Any?>,
      forceShow: Boolean = false,
      startExpanded: Boolean = true,
    ) {
      val intent = Intent(context, IslandOverlayService::class.java).apply {
        action = ACTION_SHOW
        putExtra("id", payload["id"]?.toString() ?: "")
        putExtra("kind", payload["kind"]?.toString() ?: "pending")
        putExtra("project", payload["project"]?.toString() ?: "Antigravity")
        putExtra("headline", payload["headline"]?.toString() ?: "")
        putExtra("badgeText", payload["badgeText"]?.toString() ?: "")
        putExtra("ctaLabel", payload["ctaLabel"]?.toString() ?: "去回复")
        putExtra("compactLeading", payload["compactLeading"]?.toString() ?: "")
        putExtra("compactTrailing", payload["compactTrailing"]?.toString() ?: "")
        putExtra("questionCount", (payload["questionCount"] as? Number)?.toInt() ?: 0)
        putExtra("conversationId", payload["conversationId"]?.toString() ?: "")
        putExtra("isDark", payload["isDark"] as? Boolean ?: IslandPrefs.isDark(context))
        putExtra("logoStyle", payload["logoStyle"]?.toString() ?: IslandPrefs.logoStyle(context))
        putExtra("forceShow", forceShow)
        putExtra("startExpanded", startExpanded)
      }
      safeStart(context, intent)
    }

    fun hideTemporarily(context: Context) {
      safeStart(
        context,
        Intent(context, IslandOverlayService::class.java).apply { action = ACTION_HIDE_TEMP },
      )
    }

    fun dismiss(context: Context) {
      safeStart(
        context,
        Intent(context, IslandOverlayService::class.java).apply { action = ACTION_DISMISS },
      )
    }

    private fun safeStart(context: Context, intent: Intent) {
      try {
        context.startService(intent)
      } catch (_: IllegalStateException) {
      }
    }
  }
}
