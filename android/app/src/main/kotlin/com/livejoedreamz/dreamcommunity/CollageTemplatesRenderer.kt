package com.livejoedreamz.dreamcommunity

import android.graphics.*
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import kotlin.math.*

/**
 * Style A — "Instagram Reels / CapCut Highlight Dump" 9:16 Video Collage Renderer.
 *
 *  - Intro Slide (1.5s): Bold "MY D.R.E.A.M DAY" + date opener.
 *  - Smart Media Slides (1-by-1 per photo/video):
 *      * Portrait (height > width)  -> Full-screen 9:16 edge-to-edge.
 *      * Landscape (width >= height) -> Stay as is (zero zoom, zero crop) inside a sleek rounded
 *        cinema card over a soft darkened ambient backdrop.
 *  - Clean Pill + Subtitles: Glowing pillar tag (e.g. "D · DESTINATION") + crisp 2-line Reels caption.
 *  - Outro Slide (1.2s): Branded "D.R.E.A.M JOURNAL · LIVEJOEDREAMZ" closing card.
 */
object CollageTemplatesRenderer {

    private fun easeOutCubic(t: Float): Float {
        val c = t.coerceIn(0f, 1f)
        return 1f - (1f - c).pow(3)
    }

    /**
     * 1.5s Opening Title Card ("MY D.R.E.A.M DAY" + date).
     */
    fun renderIntroFrame(
        canvas: Canvas,
        width: Int,
        height: Int,
        dateLabel: String,
        t: Float
    ) {
        val w = width.toFloat()
        val h = height.toFloat()
        val s = w / 720f
        val enterT = easeOutCubic((t / 0.35f).coerceIn(0f, 1f))
        val exitT = if (t > 0.82f) easeOutCubic(((1f - t) / 0.18f).coerceIn(0f, 1f)) else 1f
        val alpha = (enterT * exitT * 255f).roundToInt().coerceIn(0, 255)

        drawDarkSpaceCanvas(canvas, w, h, s, t, 0xFF00DBE9.toInt())

        val lift = (1f - enterT) * 32f * s
        val scaleIn = 0.94f + 0.06f * enterT

        canvas.save()
        canvas.scale(scaleIn, scaleIn, w * 0.5f, h * 0.48f)

        // Small eyebrow
        val eyebrow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(alpha, 0, 219, 233)
            textSize = 18f * s
            typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            letterSpacing = 0.24f
            textAlign = Paint.Align.CENTER
        }
        canvas.drawText("D.R.E.A.M JOURNAL", w * 0.5f, h * 0.43f + lift, eyebrow)

        // Bold Hero Headline
        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(alpha, 255, 255, 255)
            textSize = 56f * s
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            letterSpacing = 0.04f
            textAlign = Paint.Align.CENTER
        }
        canvas.drawText("MY D.R.E.A.M DAY", w * 0.5f, h * 0.50f + lift, titlePaint)

        // Animated cyan accent bar wiping out from center
        val barW = 140f * s * enterT
        val barPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(alpha, 0, 219, 233)
        }
        canvas.drawRoundRect(
            RectF(w * 0.5f - barW / 2f, h * 0.525f + lift, w * 0.5f + barW / 2f, h * 0.525f + 5f * s + lift),
            3f * s, 3f * s, barPaint
        )

        // Clean date pill
        if (dateLabel.isNotBlank()) {
            val dateText = dateLabel.uppercase()
            val datePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(alpha, 226, 238, 248)
                textSize = 20f * s
                typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
                letterSpacing = 0.14f
                textAlign = Paint.Align.CENTER
            }
            val tw = datePaint.measureText(dateText)
            val pillTop = h * 0.56f + lift
            val pillRect = RectF(
                w * 0.5f - tw / 2f - 24f * s,
                pillTop,
                w * 0.5f + tw / 2f + 24f * s,
                pillTop + 44f * s
            )
            val pillBg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb((alpha * 0.14f).roundToInt(), 255, 255, 255)
            }
            val pillBorder = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1.4f * s
                color = Color.argb((alpha * 0.35f).roundToInt(), 0, 219, 233)
            }
            canvas.drawRoundRect(pillRect, 22f * s, 22f * s, pillBg)
            canvas.drawRoundRect(pillRect, 22f * s, 22f * s, pillBorder)
            val textY = pillRect.centerY() - (datePaint.ascent() + datePaint.descent()) / 2f
            canvas.drawText(dateText, w * 0.5f, textY, datePaint)
        }

        canvas.restore()
    }

    /**
     * 1.2s Branded Closing Card ("D.R.E.A.M JOURNAL · LIVEJOEDREAMZ").
     */
    fun renderOutroFrame(
        canvas: Canvas,
        width: Int,
        height: Int,
        t: Float
    ) {
        val w = width.toFloat()
        val h = height.toFloat()
        val s = w / 720f
        val enterT = easeOutCubic((t / 0.35f).coerceIn(0f, 1f))
        val alpha = (enterT * 255f).roundToInt().coerceIn(0, 255)

        drawDarkSpaceCanvas(canvas, w, h, s, t, 0xFF00DBE9.toInt())

        val lift = (1f - enterT) * 24f * s
        val mainPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(alpha, 255, 255, 255)
            textSize = 46f * s
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            letterSpacing = 0.08f
            textAlign = Paint.Align.CENTER
        }
        canvas.drawText("D.R.E.A.M JOURNAL", w * 0.5f, h * 0.48f + lift, mainPaint)

        val lineW = 110f * s * enterT
        val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(alpha, 0, 219, 233)
        }
        canvas.drawRoundRect(
            RectF(w * 0.5f - lineW / 2f, h * 0.505f + lift, w * 0.5f + lineW / 2f, h * 0.505f + 4f * s + lift),
            2f * s, 2f * s, linePaint
        )

        val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb((alpha * 0.85f).roundToInt(), 0, 219, 233)
            textSize = 20f * s
            typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            letterSpacing = 0.26f
            textAlign = Paint.Align.CENTER
        }
        canvas.drawText("LIVEJOEDREAMZ", w * 0.5f, h * 0.555f + lift, subPaint)
    }

    /**
     * Smart Reels Media Slide (1 slide per photo or video, or clean quote slide if text-only).
     */
    fun renderFrame(
        canvas: Canvas,
        width: Int,
        height: Int,
        @Suppress("UNUSED_PARAMETER") templateStyle: String,
        dateLabel: String,
        letter: String,
        title: String,
        accentColor: Int,
        caption: String,
        sceneIndex: Int,
        totalScenes: Int,
        localProgress: Float,
        photos: List<Bitmap>,
        videoFrame: Bitmap?
    ) {
        val w = width.toFloat()
        val h = height.toFloat()
        val s = w / 720f
        val rAcc = Color.red(accentColor)
        val gAcc = Color.green(accentColor)
        val bAcc = Color.blue(accentColor)

        val enterT = easeOutCubic((localProgress / 0.14f).coerceIn(0f, 1f))
        val exitT = if (localProgress > 0.90f) {
            easeOutCubic(((1f - localProgress) / 0.10f).coerceIn(0f, 1f))
        } else 1f
        val slideAlpha = (enterT * exitT).coerceIn(0f, 1f)

        val mediaBmp = videoFrame ?: photos.firstOrNull()

        if (mediaBmp != null) {
            val isPortrait = mediaBmp.height > mediaBmp.width
            if (isPortrait) {
                // Portrait photo/video -> Full-screen 9:16 edge-to-edge!
                canvas.drawColor(0xFF040B14.toInt())
                drawCoverBitmap(canvas, mediaBmp, RectF(0f, 0f, w, h), 1.0f)
            } else {
                // Landscape / Square -> Stay as is (zero zoom, zero crop) inside a sleek rounded cinema frame
                // over a soft darkened ambient backdrop of the same media!
                canvas.drawColor(0xFF040D19.toInt())
                drawCoverBitmap(canvas, mediaBmp, RectF(0f, 0f, w, h), 1.18f, alpha = 68)
                // Dark ambient veil + subtle accent radial glow so foreground card pops cleanly
                canvas.drawColor(Color.argb(175, 4, 13, 25))
                val glow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    shader = RadialGradient(
                        w * 0.5f, h * 0.46f, w * 0.75f,
                        Color.argb(38, rAcc, gAcc, bAcc), Color.TRANSPARENT, Shader.TileMode.CLAMP
                    )
                }
                canvas.drawRect(0f, 0f, w, h, glow)

                // Compute exact fit-contain card bounds (zero crop, zero zoom)
                val availRect = RectF(26f * s, h * 0.17f, w - 26f * s, h * 0.72f)
                val fitRect = computeFitRect(mediaBmp, availRect)
                val cardR = 20f * s

                // Soft cinema drop shadow
                val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(135, 0, 0, 0) }
                canvas.drawRoundRect(
                    RectF(fitRect.left, fitRect.top + 14f * s, fitRect.right, fitRect.bottom + 14f * s),
                    cardR, cardR, shadowPaint
                )

                // Rounded cinema frame (exact original aspect ratio!)
                canvas.save()
                val clipPath = Path().apply { addRoundRect(fitRect, cardR, cardR, Path.Direction.CW) }
                canvas.clipPath(clipPath)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                canvas.drawBitmap(mediaBmp, null, fitRect, paint)
                canvas.restore()

                // Crisp hairline border
                val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 1.6f * s
                    color = Color.argb(75, 255, 255, 255)
                }
                canvas.drawRoundRect(fitRect, cardR, cardR, borderPaint)
            }
        } else {
            // Clean minimalist text-only Reels quote slide
            drawDarkSpaceCanvas(canvas, w, h, s, localProgress, accentColor)
            val quoteText = if (caption.isNotBlank()) caption else title
            val clipped = if (quoteText.length > 220) quoteText.substring(0, 217) + "..." else quoteText
            val qPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = 38f * s
                typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            }
            val padX = 48f * s
            val layout = buildStaticLayout(clipped, qPaint, (w - padX * 2).toInt(), 8, Layout.Alignment.ALIGN_CENTER)
            val lift = (1f - enterT) * 20f * s
            canvas.save()
            canvas.translate(padX, h * 0.48f - layout.height / 2f + lift)
            layout.draw(canvas)
            canvas.restore()
        }

        // Top & Bottom subtle readability gradients (clean Reels feel, zero heavy cards)
        val topScrim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, 0f, h * 0.16f, Color.argb(150, 4, 10, 18), Color.TRANSPARENT, Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, w, h * 0.16f, topScrim)

        val bottomScrim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, h * 0.66f, 0f, h,
                intArrayOf(Color.TRANSPARENT, Color.argb(165, 4, 10, 18), Color.argb(232, 4, 10, 18)),
                floatArrayOf(0f, 0.45f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, h * 0.66f, w, h, bottomScrim)

        // Ultra-slim Top Story Progress Bar
        drawMinimalStoryBar(canvas, w, s, sceneIndex, totalScenes, localProgress, Color.WHITE)

        // Quiet top-right date stamp
        if (dateLabel.isNotBlank()) {
            val datePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(190, 255, 255, 255)
                textSize = 15f * s
                typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
                letterSpacing = 0.12f
                textAlign = Paint.Align.RIGHT
                setShadowLayer(6f * s, 0f, 2f * s, Color.argb(140, 0, 0, 0))
            }
            canvas.drawText(dateLabel.uppercase(), w - 28f * s, 72f * s, datePaint)
        }

        // Clean Glowing Pillar Tag Pill + 2-Line Reels Caption at Lower-Left
        val padX = 32f * s
        val capLift = (1f - enterT) * 18f * s
        val capAlpha = (enterT * 255f).roundToInt().coerceIn(0, 255)

        val shortLetter = if (letter.length > 2) "D" else letter
        val pillLabel = if (letter.equals("DREAM", ignoreCase = true)) {
            "DREAM"
        } else {
            "$shortLetter  ·  ${title.uppercase()}"
        }

        val pillTextPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(capAlpha, rAcc, gAcc, bAcc)
            textSize = 15.5f * s
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            letterSpacing = 0.12f
        }
        val pillW = pillTextPaint.measureText(pillLabel) + 30f * s
        val pillH = 34f * s

        // Measure 2-line caption height to anchor cleanly above bottom
        val showBottomCaption = mediaBmp != null && caption.isNotBlank()
        var captionLayout: StaticLayout? = null
        if (showBottomCaption) {
            val cleaned = caption.trim().let { if (it.length > 120) it.substring(0, 117) + "..." else it }
            val subPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(capAlpha, 255, 255, 255)
                textSize = 26f * s
                typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
                setShadowLayer(10f * s, 0f, 3f * s, Color.argb(190, 0, 0, 0))
            }
            captionLayout = buildStaticLayout(cleaned, subPaint, (w - padX * 2).toInt(), 2, Layout.Alignment.ALIGN_NORMAL)
        }

        val bottomAnchorY = h - 76f * s + capLift
        val captionH = captionLayout?.height?.toFloat() ?: 0f
        val pillTop = if (showBottomCaption) {
            bottomAnchorY - captionH - 14f * s - pillH
        } else {
            bottomAnchorY - pillH
        }

        val pillRect = RectF(padX, pillTop, padX + pillW, pillTop + pillH)
        val pillBg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb((capAlpha * 0.22f).roundToInt(), rAcc, gAcc, bAcc)
        }
        val pillBorder = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.5f * s
            color = Color.argb((capAlpha * 0.78f).roundToInt(), rAcc, gAcc, bAcc)
        }
        canvas.drawRoundRect(pillRect, pillH / 2f, pillH / 2f, pillBg)
        canvas.drawRoundRect(pillRect, pillH / 2f, pillH / 2f, pillBorder)
        val pillTextY = pillRect.centerY() - (pillTextPaint.ascent() + pillTextPaint.descent()) / 2f
        canvas.drawText(pillLabel, pillRect.left + 15f * s, pillTextY, pillTextPaint)

        if (captionLayout != null) {
            canvas.save()
            canvas.translate(padX, pillRect.bottom + 14f * s)
            captionLayout.draw(canvas)
            canvas.restore()
        }

        // Subtle bottom-left brand watermark
        val wmPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(130, 255, 255, 255)
            textSize = 13f * s
            typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            letterSpacing = 0.20f
        }
        canvas.drawText("LIVEJOEDREAMZ", padX, h - 28f * s, wmPaint)

        // Smooth dip-to-dark cross-fade on slide boundaries
        if (slideAlpha < 0.995f) {
            val veilAlpha = ((1f - slideAlpha) * 200f).roundToInt().coerceIn(0, 200)
            canvas.drawColor(Color.argb(veilAlpha, 4, 13, 25))
        }
    }

    private fun drawDarkSpaceCanvas(canvas: Canvas, w: Float, h: Float, s: Float, t: Float, accentColor: Int) {
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, w, h,
                intArrayOf(0xFF040D19.toInt(), 0xFF081B31.toInt(), 0xFF040D19.toInt()),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, 0f, w, h, bg)

        val dx = sin(t * Math.PI.toFloat()) * 36f * s
        val orb1 = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                w * 0.25f + dx, h * 0.28f, w * 0.72f,
                Color.argb(54, Color.red(accentColor), Color.green(accentColor), Color.blue(accentColor)),
                Color.TRANSPARENT, Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, 0f, w, h * 0.65f, orb1)

        val orb2 = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                w * 0.78f - dx, h * 0.72f, w * 0.68f,
                Color.argb(36, 255, 171, 240), Color.TRANSPARENT, Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, h * 0.35f, w, h, orb2)
    }

    private fun computeFitRect(bmp: Bitmap, bounds: RectF): RectF {
        val bw = bmp.width.toFloat().coerceAtLeast(1f)
        val bh = bmp.height.toFloat().coerceAtLeast(1f)
        val sc = min(bounds.width() / bw, bounds.height() / bh)
        val dw = bw * sc
        val dh = bh * sc
        val left = bounds.centerX() - dw / 2f
        val top = bounds.centerY() - dh / 2f
        return RectF(left, top, left + dw, top + dh)
    }

    private fun drawCoverBitmap(canvas: Canvas, bmp: Bitmap, dest: RectF, zoom: Float, alpha: Int = 255) {
        val bw = bmp.width.toFloat()
        val bh = bmp.height.toFloat()
        if (bw <= 0f || bh <= 0f) return
        val sc = max(dest.width() / bw, dest.height() / bh) * zoom
        val dw = bw * sc
        val dh = bh * sc
        val left = dest.centerX() - dw / 2f
        val top = dest.centerY() - dh / 2f

        canvas.save()
        canvas.clipRect(dest)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { this.alpha = alpha }
        canvas.drawBitmap(bmp, null, RectF(left, top, left + dw, top + dh), paint)
        canvas.restore()
    }

    private fun drawMinimalStoryBar(
        canvas: Canvas,
        w: Float,
        s: Float,
        sceneIndex: Int,
        totalScenes: Int,
        t: Float,
        fillColor: Int
    ) {
        val padX = 26f * s
        val top = 34f * s
        val gap = 6f * s
        val barH = 4f * s
        val segW = (w - padX * 2 - gap * (totalScenes - 1)) / max(1, totalScenes)
        val track = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(65, 255, 255, 255) }
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = fillColor }

        for (i in 0 until totalScenes) {
            val x = padX + i * (segW + gap)
            canvas.drawRoundRect(RectF(x, top, x + segW, top + barH), barH, barH, track)
            val p = when {
                i < sceneIndex -> 1f
                i == sceneIndex -> t.coerceIn(0.04f, 1f)
                else -> 0f
            }
            if (p > 0f) {
                canvas.drawRoundRect(RectF(x, top, x + segW * p, top + barH), barH, barH, fill)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun buildStaticLayout(
        text: String,
        paint: TextPaint,
        width: Int,
        maxLines: Int,
        alignment: Layout.Alignment
    ): StaticLayout {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            StaticLayout.Builder.obtain(text, 0, text.length, paint, max(1, width))
                .setAlignment(alignment)
                .setLineSpacing(4f, 1.15f)
                .setMaxLines(maxLines)
                .build()
        } else {
            StaticLayout(text, paint, max(1, width), alignment, 1.15f, 4f, false)
        }
    }
}
