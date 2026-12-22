package com.livejoedreamz.dreamcommunity

import android.graphics.*
import android.media.*
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Surface
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.min

/**
 * Hardware-accelerated on-device H.264 MP4 Video Collage Encoder for D.R.E.A.M Journal.
 * Supports 3 distinct pro templates (Editorial, 35mm Film, Scrapbook) via CollageTemplatesRenderer.
 * Runs completely off the UI thread with live progress callbacks and instant cancellation.
 */
class JournalVideoCollageEncoder(private val channel: MethodChannel) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val isCancelled = AtomicBoolean(false)
    private var activeThread: Thread? = null

    fun cancel() {
        isCancelled.set(true)
    }

    fun render(args: Map<String, Any?>, result: MethodChannel.Result) {
        if (activeThread?.isAlive == true) {
            isCancelled.set(true)
            try {
                activeThread?.join(500)
            } catch (_: Exception) {}
        }
        isCancelled.set(false)

        val outputPath = args["outputPath"] as? String
        if (outputPath.isNullOrEmpty()) {
            result.error("INVALID_ARGS", "Missing outputPath", null)
            return
        }

        val width = ((args["width"] as? Number)?.toInt() ?: 720).let { it - (it % 16) }
        val height = ((args["height"] as? Number)?.toInt() ?: 1280).let { it - (it % 16) }
        val fps = (args["fps"] as? Number)?.toInt() ?: 24
        val bitrate = (args["bitrate"] as? Number)?.toInt() ?: 3_500_000
        val dateLabel = (args["dateLabel"] as? String) ?: ""
        val templateStyle = (args["templateStyle"] as? String) ?: "editorial"
        @Suppress("UNCHECKED_CAST")
        val rawScenes = (args["scenes"] as? List<Map<String, Any?>>) ?: emptyList()

        if (rawScenes.isEmpty()) {
            result.error("NO_SCENES", "No journal content available to export", null)
            return
        }

        val thread = Thread {
            try {
                encodeToMp4(
                    outputPath = outputPath,
                    width = width,
                    height = height,
                    fps = fps,
                    bitrate = bitrate,
                    dateLabel = dateLabel,
                    templateStyle = templateStyle,
                    scenes = rawScenes
                )
                if (isCancelled.get()) {
                    try { File(outputPath).delete() } catch (_: Exception) {}
                    mainHandler.post { result.error("CANCELLED", "Export cancelled", null) }
                } else {
                    mainHandler.post { result.success(outputPath) }
                }
            } catch (e: Throwable) {
                try { File(outputPath).delete() } catch (_: Exception) {}
                mainHandler.post {
                    result.error("ENCODE_ERROR", e.message ?: "Failed to render video collage", null)
                }
            }
        }
        activeThread = thread
        thread.start()
    }

    private fun postProgress(progress: Double, stage: String) {
        mainHandler.post {
            try {
                channel.invokeMethod(
                    "onProgress",
                    mapOf("progress" to progress.coerceIn(0.0, 1.0), "stage" to stage)
                )
            } catch (_: Exception) {}
        }
    }

    private fun encodeToMp4(
        outputPath: String,
        width: Int,
        height: Int,
        fps: Int,
        bitrate: Int,
        dateLabel: String,
        templateStyle: String,
        scenes: List<Map<String, Any?>>
    ) {
        val outFile = File(outputPath)
        outFile.parentFile?.mkdirs()
        if (outFile.exists()) outFile.delete()

        val mimeType = MediaFormat.MIMETYPE_VIDEO_AVC
        val format = MediaFormat.createVideoFormat(mimeType, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }

        val encoder = MediaCodec.createEncoderByType(mimeType)
        val bufferInfo = MediaCodec.BufferInfo()
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var trackIndex = -1
        var inputSurface: Surface? = null

        try {
            encoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            inputSurface = encoder.createInputSurface()
            encoder.start()
            muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

            // Expand each populated letter into individual sequential slides:
            // Every photo and every video gets its own full-bleed slide (1-by-1).
            val slidePlans = mutableListOf<SlidePlan>()
            for (scene in scenes) {
                val letter = (scene["letter"] as? String) ?: "D"
                val title = (scene["title"] as? String) ?: "DREAM"
                val accentColor = (scene["accentColor"] as? Number)?.toInt() ?: 0xFF00DBE9.toInt()
                val caption = (scene["caption"] as? String) ?: ""
                @Suppress("UNCHECKED_CAST")
                val videoPaths = (scene["videoPaths"] as? List<String>)?.filter { File(it).exists() }?.take(3) ?: emptyList()
                @Suppress("UNCHECKED_CAST")
                val imagePaths = (scene["imagePaths"] as? List<String>)?.filter { File(it).exists() }?.take(4) ?: emptyList()

                if (imagePaths.isEmpty() && videoPaths.isEmpty()) {
                    val durMs = 2400L
                    slidePlans.add(
                        SlidePlan(
                            letter = letter,
                            title = title,
                            accentColor = accentColor,
                            caption = caption,
                            imagePath = null,
                            videoPath = null,
                            durationMs = durMs,
                            totalFrames = max(1, ((durMs * fps) / 1000L).toInt())
                        )
                    )
                } else {
                    for (imgPath in imagePaths) {
                        val durMs = 2200L
                        slidePlans.add(
                            SlidePlan(
                                letter = letter,
                                title = title,
                                accentColor = accentColor,
                                caption = caption,
                                imagePath = imgPath,
                                videoPath = null,
                                durationMs = durMs,
                                totalFrames = max(1, ((durMs * fps) / 1000L).toInt())
                            )
                        )
                    }
                    for (vidPath in videoPaths) {
                        val durMs = probeVideoDurationMs(vidPath).coerceIn(1500L, 4500L)
                        slidePlans.add(
                            SlidePlan(
                                letter = letter,
                                title = title,
                                accentColor = accentColor,
                                caption = caption,
                                imagePath = null,
                                videoPath = vidPath,
                                durationMs = durMs,
                                totalFrames = max(1, ((durMs * fps) / 1000L).toInt())
                            )
                        )
                    }
                }
            }

            val introFrames = max(1, ((1500L * fps) / 1000L).toInt())
            val outroFrames = max(1, ((1200L * fps) / 1000L).toInt())
            val totalFramesAll = max(1, introFrames + slidePlans.sumOf { it.totalFrames } + outroFrames)
            var renderedFrames = 0
            var writtenVideoFrames = 0L
            val frameDurationUs = 1_000_000L / fps

            // 1. Intro Slide (1.5s — "MY D.R.E.A.M DAY")
            postProgress(0.02, "Rendering Intro...")
            for (f in 0 until introFrames) {
                if (isCancelled.get()) break
                val t = if (introFrames > 1) f.toFloat() / (introFrames - 1) else 1f
                val canvas = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    inputSurface.lockHardwareCanvas()
                } else {
                    inputSurface.lockCanvas(null)
                }
                try {
                    CollageTemplatesRenderer.renderIntroFrame(canvas, width, height, dateLabel, t)
                } finally {
                    inputSurface.unlockCanvasAndPost(canvas)
                }
                drainEncoder(encoder, bufferInfo, muxer, { idx ->
                    trackIndex = idx
                    muxerStarted = true
                }, { trackIndex }, { muxerStarted }, {
                    val pts = writtenVideoFrames * frameDurationUs
                    writtenVideoFrames++
                    pts
                }, false)
                renderedFrames++
            }

            // 2. Sequential Media Slides (1-by-1 per photo/video)
            for ((slideIdx, slide) in slidePlans.withIndex()) {
                if (isCancelled.get()) break

                val stageLabel = "Rendering ${slide.title} (${slideIdx + 1}/${slidePlans.size})..."
                postProgress(renderedFrames.toDouble() / totalFramesAll, stageLabel)

                val photoBmp = slide.imagePath?.let { decodeSampledBitmap(it, width, height) }
                val videoReader = slide.videoPath?.let { SequentialVideoFrameReader.open(it, width, height) }

                try {
                    val totalSlideFrames = slide.totalFrames
                    for (f in 0 until totalSlideFrames) {
                        if (isCancelled.get()) break
                        val localT = if (totalSlideFrames > 1) f.toFloat() / (totalSlideFrames - 1) else 1f
                        val timeSec = f.toDouble() / fps.toDouble()
                        val liveFrame = videoReader?.getFrameAtSeconds(timeSec)

                        drawSceneFrame(
                            surface = inputSurface,
                            width = width,
                            height = height,
                            dateLabel = dateLabel,
                            templateStyle = templateStyle,
                            slide = slide,
                            sceneIndex = slideIdx,
                            totalScenes = slidePlans.size,
                            localProgress = localT,
                            photos = if (photoBmp != null) listOf(photoBmp) else emptyList(),
                            videoFrame = liveFrame
                        )
                        drainEncoder(encoder, bufferInfo, muxer, { idx ->
                            trackIndex = idx
                            muxerStarted = true
                        }, { trackIndex }, { muxerStarted }, {
                            val pts = writtenVideoFrames * frameDurationUs
                            writtenVideoFrames++
                            pts
                        }, false)

                        renderedFrames++
                        if (renderedFrames % 6 == 0) {
                            postProgress(renderedFrames.toDouble() / totalFramesAll, stageLabel)
                        }
                    }
                } finally {
                    videoReader?.release()
                    photoBmp?.recycle()
                }
            }

            // 3. Branded Outro Slide (1.2s — "D.R.E.A.M JOURNAL · LIVEJOEDREAMZ")
            if (!isCancelled.get()) {
                postProgress(renderedFrames.toDouble() / totalFramesAll, "Rendering Outro...")
                for (f in 0 until outroFrames) {
                    if (isCancelled.get()) break
                    val t = if (outroFrames > 1) f.toFloat() / (outroFrames - 1) else 1f
                    val canvas = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        inputSurface.lockHardwareCanvas()
                    } else {
                        inputSurface.lockCanvas(null)
                    }
                    try {
                        CollageTemplatesRenderer.renderOutroFrame(canvas, width, height, t)
                    } finally {
                        inputSurface.unlockCanvasAndPost(canvas)
                    }
                    drainEncoder(encoder, bufferInfo, muxer, { idx ->
                        trackIndex = idx
                        muxerStarted = true
                    }, { trackIndex }, { muxerStarted }, {
                        val pts = writtenVideoFrames * frameDurationUs
                        writtenVideoFrames++
                        pts
                    }, false)
                    renderedFrames++
                }
            }

            if (!isCancelled.get()) {
                encoder.signalEndOfInputStream()
                drainEncoder(encoder, bufferInfo, muxer, { idx ->
                    trackIndex = idx
                    muxerStarted = true
                }, { trackIndex }, { muxerStarted }, {
                    val pts = writtenVideoFrames * frameDurationUs
                    writtenVideoFrames++
                    pts
                }, true)
                postProgress(1.0, "Finalizing MP4...")
            }
        } finally {
            try { inputSurface?.release() } catch (_: Exception) {}
            try { encoder.stop() } catch (_: Exception) {}
            try { encoder.release() } catch (_: Exception) {}
            try {
                if (muxerStarted) muxer?.stop()
                muxer?.release()
            } catch (_: Exception) {}
        }
    }

    private fun drawSceneFrame(
        surface: Surface,
        width: Int,
        height: Int,
        dateLabel: String,
        templateStyle: String,
        slide: SlidePlan,
        sceneIndex: Int,
        totalScenes: Int,
        localProgress: Float,
        photos: List<Bitmap>,
        videoFrame: Bitmap?
    ) {
        val canvas: Canvas = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            surface.lockHardwareCanvas()
        } else {
            surface.lockCanvas(null)
        }

        try {
            CollageTemplatesRenderer.renderFrame(
                canvas = canvas,
                width = width,
                height = height,
                templateStyle = templateStyle,
                dateLabel = dateLabel,
                letter = slide.letter,
                title = slide.title,
                accentColor = slide.accentColor,
                caption = slide.caption,
                sceneIndex = sceneIndex,
                totalScenes = totalScenes,
                localProgress = localProgress,
                photos = photos,
                videoFrame = videoFrame
            )
        } finally {
            surface.unlockCanvasAndPost(canvas)
        }
    }

    /**
     * True sequential frame-by-frame video reader.
     * Uses Android API 28+ MediaMetadataRetriever.getFramesAtIndex() in small sliding batches
     * so every real P/B frame is decoded in exact playback order (never frozen on keyframes!).
     */
    private class SequentialVideoFrameReader private constructor(
        private val retriever: MediaMetadataRetriever,
        private val durationMs: Long,
        private val totalFrameCount: Int,
        private val sourceFps: Double,
        private val maxW: Int,
        private val maxH: Int
    ) {
        private var batchStartIndex = -1
        private var batchFrames: List<Bitmap> = emptyList()
        private var lastFallbackBitmap: Bitmap? = null
        private var lastFallbackTimeMs: Long = -1L

        companion object {
            private const val BATCH_SIZE = 12

            fun open(path: String, maxW: Int, maxH: Int): SequentialVideoFrameReader? {
                val file = File(path)
                if (!file.exists() || file.length() <= 0L) {
                    Log.w("DreamVideoCollage", "Video file missing or empty: $path")
                    return null
                }
                val r = MediaMetadataRetriever()
                return try {
                    r.setDataSource(path)
                    val durMs = (r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 3000L)
                        .coerceAtLeast(500L)
                    val count = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_FRAME_COUNT)?.toIntOrNull() ?: 0
                    } else {
                        0
                    }
                    val fps = if (count > 0) {
                        (count.toDouble() / (durMs.toDouble() / 1000.0)).coerceIn(10.0, 60.0)
                    } else {
                        24.0
                    }
                    Log.d("DreamVideoCollage", "Opened video: $path (${file.length()}B, ${durMs}ms, frames=$count, fps=$fps)")
                    SequentialVideoFrameReader(r, durMs, count, fps, maxW, maxH)
                } catch (e: Exception) {
                    Log.e("DreamVideoCollage", "Failed to open video $path: ${e.message}")
                    try { r.release() } catch (_: Exception) {}
                    null
                }
            }
        }

        fun getFrameAtSeconds(timeSec: Double): Bitmap? {
            // Fast sequential batch decoding on API 28+ (true smooth video motion!)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && totalFrameCount > 1) {
                val targetIdx = ((timeSec * sourceFps).toInt()) % totalFrameCount
                if (batchStartIndex < 0 || targetIdx < batchStartIndex || targetIdx >= batchStartIndex + batchFrames.size) {
                    loadBatch(targetIdx)
                }
                val localOffset = targetIdx - batchStartIndex
                if (localOffset in batchFrames.indices) {
                    return batchFrames[localOffset]
                }
            }

            // Fallback: getFrameAtTime with OPTION_CLOSEST (avoiding getScaledFrameAtTime sync-snap bug)
            val timeMs = ((timeSec * 1000.0).toLong()) % durationMs
            if (lastFallbackBitmap != null && kotlin.math.abs(timeMs - lastFallbackTimeMs) < 70L) {
                return lastFallbackBitmap
            }
            val raw = try {
                retriever.getFrameAtTime(timeMs * 1000L, MediaMetadataRetriever.OPTION_CLOSEST)
                    ?: retriever.getFrameAtTime(timeMs * 1000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            } catch (_: Exception) {
                null
            }
            if (raw != null) {
                val scaled = scaleDownIfNeeded(raw, maxW, maxH)
                if (scaled !== raw) raw.recycle()
                lastFallbackBitmap?.recycle()
                lastFallbackBitmap = scaled
                lastFallbackTimeMs = timeMs
            }
            return lastFallbackBitmap
        }

        private fun loadBatch(startIdx: Int) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
            batchFrames.forEach { it.recycle() }
            batchFrames = emptyList()
            batchStartIndex = startIdx

            val count = min(BATCH_SIZE, totalFrameCount - startIdx).coerceAtLeast(1)
            try {
                val rawList = retriever.getFramesAtIndex(startIdx, count)
                batchFrames = rawList.map { bmp ->
                    val scaled = scaleDownIfNeeded(bmp, maxW, maxH)
                    if (scaled !== bmp) bmp.recycle()
                    scaled
                }
            } catch (e: Exception) {
                Log.w("DreamVideoCollage", "getFramesAtIndex($startIdx, $count) failed: ${e.message}")
                batchFrames = emptyList()
            }
        }

        private fun scaleDownIfNeeded(bmp: Bitmap, maxW: Int, maxH: Int): Bitmap {
            if (bmp.width <= maxW && bmp.height <= maxH) return bmp
            val ratio = min(maxW.toFloat() / bmp.width, maxH.toFloat() / bmp.height)
            val newW = max(16, (bmp.width * ratio).toInt())
            val newH = max(16, (bmp.height * ratio).toInt())
            return Bitmap.createScaledBitmap(bmp, newW, newH, true)
        }

        fun release() {
            batchFrames.forEach { it.recycle() }
            batchFrames = emptyList()
            lastFallbackBitmap?.recycle()
            lastFallbackBitmap = null
            try { retriever.release() } catch (_: Exception) {}
        }
    }

    private fun probeVideoDurationMs(path: String): Long {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(path)
            retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 3000L
        } catch (_: Exception) {
            3000L
        } finally {
            try { retriever.release() } catch (_: Exception) {}
        }
    }

    private fun decodeSampledBitmap(path: String, reqWidth: Int, reqHeight: Int): Bitmap? {
        return try {
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, opts)
            var inSampleSize = 1
            if (opts.outHeight > reqHeight || opts.outWidth > reqWidth) {
                val halfH = opts.outHeight / 2
                val halfW = opts.outWidth / 2
                while ((halfH / inSampleSize) >= reqHeight && (halfW / inSampleSize) >= reqWidth) {
                    inSampleSize *= 2
                }
            }
            val decodeOpts = BitmapFactory.Options().apply {
                this.inSampleSize = inSampleSize
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            val raw = BitmapFactory.decodeFile(path, decodeOpts) ?: return null
            applyExifOrientation(path, raw)
        } catch (_: Exception) {
            null
        }
    }

    private fun applyExifOrientation(path: String, bmp: Bitmap): Bitmap {
        return try {
            val exif = ExifInterface(path)
            val orientation = exif.getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL
            )
            val matrix = Matrix()
            when (orientation) {
                ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
                ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
                ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
                ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
                ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
                ExifInterface.ORIENTATION_TRANSPOSE -> {
                    matrix.postRotate(90f)
                    matrix.postScale(-1f, 1f)
                }
                ExifInterface.ORIENTATION_TRANSVERSE -> {
                    matrix.postRotate(270f)
                    matrix.postScale(-1f, 1f)
                }
                else -> return bmp
            }
            val rotated = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, matrix, true)
            if (rotated !== bmp) bmp.recycle()
            rotated
        } catch (_: Exception) {
            bmp
        }
    }

    private fun drainEncoder(
        encoder: MediaCodec,
        bufferInfo: MediaCodec.BufferInfo,
        muxer: MediaMuxer,
        onTrackAdded: (Int) -> Unit,
        getTrackIndex: () -> Int,
        isMuxerStarted: () -> Boolean,
        nextPtsUs: () -> Long,
        endOfStream: Boolean
    ) {
        val timeoutUs = 10_000L
        while (true) {
            val outIndex = encoder.dequeueOutputBuffer(bufferInfo, timeoutUs)
            when {
                outIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!endOfStream) break
                }
                outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    val newFormat = encoder.outputFormat
                    val idx = muxer.addTrack(newFormat)
                    muxer.start()
                    onTrackAdded(idx)
                }
                outIndex >= 0 -> {
                    val encodedData = encoder.getOutputBuffer(outIndex)
                    if (encodedData != null) {
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                            bufferInfo.size = 0
                        }
                        if (bufferInfo.size != 0 && isMuxerStarted()) {
                            encodedData.position(bufferInfo.offset)
                            encodedData.limit(bufferInfo.offset + bufferInfo.size)
                            bufferInfo.presentationTimeUs = nextPtsUs()
                            muxer.writeSampleData(getTrackIndex(), encodedData, bufferInfo)
                        }
                    }
                    encoder.releaseOutputBuffer(outIndex, false)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        break
                    }
                }
            }
        }
    }

    private data class SlidePlan(
        val letter: String,
        val title: String,
        val accentColor: Int,
        val caption: String,
        val imagePath: String?,
        val videoPath: String?,
        val durationMs: Long,
        val totalFrames: Int
    )
}
