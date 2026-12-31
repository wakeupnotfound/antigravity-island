package com.juheng.antigravity_island

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Rect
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
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs
import kotlin.math.max

/**
 * Cutout-aware Dynamic Island overlay refined against real Redmi K80 / HyperOS footage:
 *
 * - Reads `DisplayCutout.boundingRects` directly to lock the black capsule dead-center onto
 *   the physical front camera lens (compensating asymmetric left icon vs right text widths).
 * - Compact Pill and Expanded Vitra Card are mutually exclusive (matching HyperOS Super Island):
 *   expanding smoothly replaces the pill with a single crisp card below the status bar;
 *   tapping outside, tapping "收起", or swiping up smoothly collapses back to the pill.
 * - Automatically stays hidden inside MainActivity and in landscape full-screen apps.
 */
class IslandOverlayService : Service() {
  private var windowManager: WindowManager? = null
  private var pillView: View? = null
  private var cardView: View? = null
  private var currentPayload: OverlayPayload? = null
  private var isExpanded = false
  private var isAnimating = false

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
      removeAllViews()
      return START_NOT_STICKY
    }

    if (resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE) {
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
    renderCurrent(animate = true)
    return START_NOT_STICKY
  }

  override fun onConfigurationChanged(newConfig: Configuration) {
    super.onConfigurationChanged(newConfig)
    if (newConfig.orientation == Configuration.ORIENTATION_LANDSCAPE) {
      removeAllViews()
    } else if (currentPayload != null && !MainActivity.isForeground) {
      renderCurrent(animate = false)
    }
  }

  private fun dp(value: Float): Int = TypedValue.applyDimension(
    TypedValue.COMPLEX_UNIT_DIP,
    value,
    resources.displayMetrics,
  ).toInt()

  private data class CutoutGeometry(
    val screenWidth: Int,
    val safeTop: Int,
    val centerX: Int,
    val centerY: Int,
    val cutoutWidth: Int,
    val cutoutHeight: Int,
  )

  private fun measureCutout(): CutoutGeometry {
    val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
    val fallbackScreenW = resources.displayMetrics.widthPixels
    val resId = resources.getIdentifier("status_bar_height", "dimen", "android")
    val fallbackSafeTop = if (resId > 0) resources.getDimensionPixelSize(resId) else dp(38f)

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
      val metrics = wm.currentWindowMetrics
      val screenW = metrics.bounds.width()
      val insets = metrics.windowInsets
      val statusInsets = insets.getInsetsIgnoringVisibility(
        WindowInsets.Type.statusBars() or WindowInsets.Type.displayCutout(),
      )
      val safeTop = if (statusInsets.top > 0) statusInsets.top else fallbackSafeTop

      val cutoutRect: Rect? = insets.displayCutout?.boundingRects
        ?.filter { it.top < safeTop * 2 && it.width() > 0 && it.height() > 0 }
        ?.minByOrNull { abs(it.centerX() - screenW / 2) }

      if (cutoutRect != null) {
        return CutoutGeometry(
          screenWidth = screenW,
          safeTop = max(safeTop, cutoutRect.bottom),
          centerX = cutoutRect.centerX(),
          centerY = cutoutRect.centerY(),
          cutoutWidth = cutoutRect.width(),
          cutoutHeight = cutoutRect.height(),
        )
      }
      return CutoutGeometry(
        screenWidth = screenW,
        safeTop = safeTop,
        centerX = screenW / 2,
        centerY = safeTop / 2,
        cutoutWidth = dp(24f),
        cutoutHeight = dp(24f),
      )
    }

    return CutoutGeometry(
      screenWidth = fallbackScreenW,
      safeTop = fallbackSafeTop,
      centerX = fallbackScreenW / 2,
      centerY = fallbackSafeTop / 2,
      cutoutWidth = dp(24f),
      cutoutHeight = dp(24f),
    )
  }

  private fun renderCurrent(animate: Boolean) {
    val payload = currentPayload ?: return
    val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
    windowManager = wm

    removeAllViews()
    isAnimating = false

    val geo = measureCutout()
    val userYOffset = dp(IslandPrefs.pillTopOffsetDp(this))
    val userGapDp = IslandPrefs.cutoutGapDp(this)
    // Auto mode uses measured cutout width (+ tiny buffer) when <= 0; otherwise user slider.
    val gapPx = if (userGapDp <= 0f) {
      (geo.cutoutWidth + dp(8f)).coerceIn(dp(26f), dp(44f))
    } else {
      dp(userGapDp.coerceIn(22f, 68f))
    }
    val cardTop = geo.safeTop + dp(IslandPrefs.cardTopMarginDp(this).coerceIn(2f, 32f))

    if (!isExpanded) {
      val (pill, xOffset, yOffset) = buildCutoutPill(payload, geo, gapPx, userYOffset)
      val params = makeParams(
        width = WindowManager.LayoutParams.WRAP_CONTENT,
        height = WindowManager.LayoutParams.WRAP_CONTENT,
        xOffset = xOffset,
        yOffset = yOffset,
        allowCutout = true,
        watchOutside = false,
      )
      pillView = pill
      wm.addView(pill, params)

      if (animate) {
        pill.scaleX = 0.88f
        pill.scaleY = 0.82f
        pill.alpha = 0f
        pill.animate()
          .scaleX(1f)
          .scaleY(1f)
          .alpha(1f)
          .setDuration(200)
          .setInterpolator(OvershootInterpolator(0.8f))
          .start()
      }
    } else {
      val card = buildExpandedCard(payload)
      val params = makeParams(
        width = WindowManager.LayoutParams.MATCH_PARENT,
        height = WindowManager.LayoutParams.WRAP_CONTENT,
        xOffset = 0,
        yOffset = cardTop,
        allowCutout = false,
        watchOutside = true,
      )
      cardView = card
      wm.addView(card, params)

      if (animate) {
        card.pivotY = 0f
        card.scaleX = 0.84f
        card.scaleY = 0.72f
        card.translationY = -dp(18f).toFloat()
        card.alpha = 0f
        card.animate()
          .scaleX(1f)
          .scaleY(1f)
          .translationY(0f)
          .alpha(1f)
          .setDuration(240)
          .setInterpolator(OvershootInterpolator(0.65f))
          .start()
      }
    }
  }

  private fun transitionToExpanded(expanded: Boolean) {
    if (isExpanded == expanded || isAnimating) return
    isAnimating = true

    val activeView = if (isExpanded) cardView else pillView
    if (activeView == null) {
      isExpanded = expanded
      renderCurrent(animate = true)
      return
    }

    activeView.animate()
      .scaleX(if (expanded) 0.92f else 0.88f)
      .scaleY(if (expanded) 0.88f else 0.76f)
      .translationY(if (expanded) 0f else -dp(14f).toFloat())
      .alpha(0f)
      .setDuration(140)
      .setInterpolator(DecelerateInterpolator())
      .withEndAction {
        isExpanded = expanded
        renderCurrent(animate = true)
      }
      .start()
  }

  private fun makeParams(
    width: Int,
    height: Int,
    xOffset: Int,
    yOffset: Int,
    allowCutout: Boolean,
    watchOutside: Boolean,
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
    if (watchOutside) {
      flags = flags or WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH
    }

    return WindowManager.LayoutParams(
      width,
      height,
      type,
      flags,
      PixelFormat.TRANSLUCENT,
    ).apply {
      gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
      x = xOffset
      y = yOffset
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
      } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
      }
    }
  }

  /**
   * Builds a sleek black capsule whose center cutout gap is MATHEMATICALLY locked
   * to the physical front camera center (`cutout.centerX`, `cutout.centerY`),
   * compensating asymmetric left icon vs right badge widths so `共2题` never drifts
   * over the camera hole or crowds the 5G status icons.
   */
  private fun buildCutoutPill(
    payload: OverlayPayload,
    geo: CutoutGeometry,
    cutoutGapPx: Int,
    userYOffsetPx: Int,
  ): Triple<View, Int, Int> {
    val pillHeight = (geo.cutoutHeight + dp(10f)).coerceIn(dp(26f), dp(32f))
    val leftWingWidth = dp(28f)

    val rightText = when {
      payload.compactTrailing.isNotEmpty() -> payload.compactTrailing
      payload.badgeText.isNotEmpty() -> payload.badgeText
      payload.kind == "completed" -> "已完成"
      payload.kind == "error" -> "异常"
      else -> "查看"
    }.take(4)

    val rightLabel = TextView(this).apply {
      text = rightText
      setTextColor(mutedDotColor(payload.kind, true))
      setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
      typeface = Typeface.DEFAULT_BOLD
      maxLines = 1
      gravity = Gravity.CENTER
      ellipsize = TextUtils.TruncateAt.END
      setPadding(dp(2f), 0, dp(8f), 0)
    }
    rightLabel.measure(
      View.MeasureSpec.makeMeasureSpec(dp(64f), View.MeasureSpec.AT_MOST),
      View.MeasureSpec.makeMeasureSpec(pillHeight, View.MeasureSpec.EXACTLY),
    )
    val rightWingWidth = rightLabel.measuredWidth.coerceAtLeast(dp(30f))

    val pill = LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = pillHeight / 2f
        setColor(Color.parseColor("#FF030406"))
        setStroke(dp(1f).coerceAtLeast(1), Color.parseColor("#3DFFFFFF"))
      }
      setOnClickListener {
        transitionToExpanded(true)
      }
    }

    val leftWing = FrameLayout(this).apply {
      setPadding(dp(6f), 0, dp(2f), 0)
    }
    leftWing.addView(
      AntigravityArchView(this, payload.logoStyle, true),
      FrameLayout.LayoutParams(dp(16f), dp(16f), Gravity.CENTER),
    )
    pill.addView(leftWing, LinearLayout.LayoutParams(leftWingWidth, pillHeight))

    // Center gap aligned directly over the physical punch-hole camera
    pill.addView(View(this), LinearLayout.LayoutParams(cutoutGapPx, pillHeight))
    pill.addView(rightLabel, LinearLayout.LayoutParams(rightWingWidth, pillHeight))

    // Offset pill center so the gap center equals geo.centerX exactly:
    // Gap center inside pill = leftWingWidth + cutoutGapPx/2
    // Pill center = (leftWingWidth + cutoutGapPx + rightWingWidth)/2
    // Shift right by (rightWingWidth - leftWingWidth)/2 + (cutout.centerX - screenCenterX)
    val xOffset = (rightWingWidth - leftWingWidth) / 2 + (geo.centerX - geo.screenWidth / 2)
    val yOffset = (geo.centerY - pillHeight / 2).coerceAtLeast(0) + userYOffsetPx

    return Triple(pill, xOffset, yOffset)
  }

  private fun buildExpandedCard(payload: OverlayPayload): View {
    val isDark = payload.isDark
    val inkPrimary = if (isDark) Color.parseColor("#F6F5F2") else Color.parseColor("#0E1014")
    val inkMuted = if (isDark) Color.parseColor("#A0A0A4") else Color.parseColor("#6B7280")
    val borderHairline = if (isDark) Color.parseColor("#2EFFFFFF") else Color.parseColor("#1F0D0D0D")
    val dotColor = mutedDotColor(payload.kind, isDark)

    val container = FrameLayout(this).apply {
      // Padding prevents the 1.25dp silver rim and shadow from clipping at window edges.
      setPadding(dp(12f), dp(6f), dp(12f), dp(12f))
    }

    val cardFrame = VitraGlassCardFrame(this, isDark).apply {
      setPadding(dp(18f), dp(15f), dp(18f), dp(13f))
      elevation = dp(10f).toFloat()
    }

    val cardContent = LinearLayout(this).apply {
      orientation = LinearLayout.VERTICAL
    }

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
      FrameLayout.LayoutParams(dp(23f), dp(23f), Gravity.CENTER),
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
        topMargin = dp(11f)
        bottomMargin = dp(11f)
      },
    )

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
        setPadding(0, dp(5f), 0, dp(12f))
      },
    )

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
        transitionToExpanded(false)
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

    // Tap outside OR swipe up collapses back into the punch-hole capsule
    var downY = 0f
    container.setOnTouchListener { _, event ->
      when (event.actionMasked) {
        MotionEvent.ACTION_OUTSIDE -> {
          transitionToExpanded(false)
          true
        }
        MotionEvent.ACTION_DOWN -> {
          downY = event.rawY
          false
        }
        MotionEvent.ACTION_UP -> {
          if (downY - event.rawY > dp(34f)) {
            transitionToExpanded(false)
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
          intArrayOf(Color.parseColor("#F59E0B"), Color.parseColor("#2EC4B6"), Color.parseColor("#2F80FF")),
          floatArrayOf(0f, 0.48f, 1f),
          Shader.TileMode.CLAMP,
        )
      }
      canvas.drawPath(path, paint)
    }
  }

  private class VitraGlassCardFrame(context: Context, private val isDark: Boolean) : FrameLayout(context) {
    private val density = resources.displayMetrics.density
    private val radius = 26f * density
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

      fillPaint.color = if (isDark) Color.parseColor("#EB111317") else Color.parseColor("#F0FFFFFF")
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
