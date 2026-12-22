package com.livejoedreamz.dreamcommunity

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var videoCollageEncoder: JournalVideoCollageEncoder? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.livejoedreamz.dreamcommunity/video_collage"
        )
        videoCollageEncoder = JournalVideoCollageEncoder(channel)

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "renderCollage" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                    videoCollageEncoder?.render(args, result)
                }
                "cancelRender" -> {
                    videoCollageEncoder?.cancel()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}

