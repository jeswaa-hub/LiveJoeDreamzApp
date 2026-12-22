import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';

/// Extracts and caches a real video frame thumbnail safely.
/// Uses a single persistent media_kit Player (never disposed) to avoid Android
/// libmpv FFI "Callback invoked after it has been deleted" crashes, plus disk + memory caching.
class JournalVideoThumbnail extends StatefulWidget {
  final String videoUrl;
  final double playIconSize;
  final bool showVideoLabel;

  const JournalVideoThumbnail({
    super.key,
    required this.videoUrl,
    this.playIconSize = 24,
    this.showVideoLabel = false,
  });

  static final Map<String, Uint8List> _frameCache = {};
  static final Map<String, Future<Uint8List?>> _inflight = {};
  static Future<void> _extractQueue = Future.value();

  // Single reusable headless player — never disposed so FFI callbacks never dangle
  static Player? _sharedPlayer;
  static VideoController? _sharedController;
  static Timer? _idleDisposeTimer;
  static int _activeExtractions = 0;

  static String _cacheKey(String url) => url.hashCode.toUnsigned(32).toRadixString(16);

  static Future<File?> _diskCacheFile(String url) async {
    try {
      final dir = await getTemporaryDirectory();
      final thumbDir = Directory('${dir.path}/journal_video_thumbs');
      if (!await thumbDir.exists()) {
        await thumbDir.create(recursive: true);
      }
      return File('${thumbDir.path}/${_cacheKey(url)}.jpg');
    } catch (_) {
      return null;
    }
  }

  /// Pre-populate memory & disk cache (e.g., right after uploading a local video).
  static void cacheFrame(String url, Uint8List bytes) {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty || bytes.isEmpty) return;
    _frameCache[cleanUrl] = bytes;
    // Save asynchronously to disk cache so it persists across restarts
    _diskCacheFile(cleanUrl).then((file) async {
      if (file != null) {
        try {
          await file.writeAsBytes(bytes, flush: true);
        } catch (_) {}
      }
    });
  }

  static Future<Uint8List?> _extractFrame(String url) async {
    if (_frameCache.containsKey(url)) return _frameCache[url];

    // Check disk cache first (instant, zero media_kit overhead)
    try {
      final file = await _diskCacheFile(url);
      if (file != null && await file.exists()) {
        final diskBytes = await file.readAsBytes();
        if (diskBytes.isNotEmpty) {
          _frameCache[url] = diskBytes;
          return diskBytes;
        }
      }
    } catch (_) {}

    if (_inflight.containsKey(url)) return _inflight[url];

    // Serialize extractions through the single persistent player
    final completer = Completer<Uint8List?>();
    _inflight[url] = completer.future;

    _extractQueue = _extractQueue.then((_) async {
      _activeExtractions++;
      _idleDisposeTimer?.cancel();
      Uint8List? bytes;
      try {
        bytes = await _doExtract(url);
      } catch (_) {
        bytes = null;
      } finally {
        _activeExtractions = (_activeExtractions - 1).clamp(0, 999);
        if (_activeExtractions == 0 && _inflight.length <= 1) {
          _scheduleIdleDispose();
        }
      }
      if (bytes != null && bytes.isNotEmpty) {
        cacheFrame(url, bytes);
      }
      _inflight.remove(url);
      if (!completer.isCompleted) {
        completer.complete(bytes);
      }
    });

    return completer.future;
  }

  static void _scheduleIdleDispose() {
    _idleDisposeTimer?.cancel();
    _idleDisposeTimer = Timer(const Duration(seconds: 2), () {
      if (_activeExtractions > 0 || _inflight.isNotEmpty) return;
      final player = _sharedPlayer;
      _sharedPlayer = null;
      _sharedController = null;
      if (player != null) {
        _extractQueue = _extractQueue.then((_) async {
          try {
            await player.stop();
            await player.dispose();
          } catch (_) {}
        });
      }
    });
  }

  static Future<Uint8List?> _doExtract(String url) async {
    try {
      _sharedPlayer ??= Player(
        configuration: const PlayerConfiguration(
          bufferSize: 4 * 1024 * 1024,
        ),
      );
      _sharedController ??= VideoController(_sharedPlayer!);

      final player = _sharedPlayer!;
      final controller = _sharedController!;

      await player.setVolume(0);

      final widthCompleter = Completer<void>();
      final widthSub = player.stream.width.listen((w) {
        if (w != null && w > 0 && !widthCompleter.isCompleted) {
          widthCompleter.complete();
        }
      });

      await player.open(Media(url), play: true);

      // Wait for first frame / video dimensions (up to 10 seconds)
      await Future.any([
        controller.waitUntilFirstFrameRendered,
        widthCompleter.future,
      ]).timeout(
        const Duration(seconds: 10),
        onTimeout: () {},
      );
      await widthSub.cancel();

      await Future.delayed(const Duration(milliseconds: 220));
      await player.pause();

      Uint8List? shot;
      for (int attempt = 0; attempt < 3; attempt++) {
        shot = await player.screenshot(format: 'image/jpeg');
        if (shot != null && shot.isNotEmpty) break;
        await Future.delayed(const Duration(milliseconds: 260));
      }

      // Stop playback to free network/decode buffers without disposing the FFI player
      await player.stop();
      return shot;
    } catch (_) {
      try {
        await _sharedPlayer?.stop();
      } catch (_) {}
      return null;
    }
  }

  @override
  State<JournalVideoThumbnail> createState() => _JournalVideoThumbnailState();
}

class _JournalVideoThumbnailState extends State<JournalVideoThumbnail> {
  Uint8List? _bytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant JournalVideoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _load();
    }
  }

  Future<void> _load() async {
    final url = widget.videoUrl.trim();
    if (url.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final cached = JournalVideoThumbnail._frameCache[url];
    if (cached != null) {
      if (mounted) {
        setState(() {
          _bytes = cached;
          _loading = false;
        });
      }
      return;
    }

    if (mounted) setState(() => _loading = true);
    final extracted = await JournalVideoThumbnail._extractFrame(url);
    if (mounted && widget.videoUrl.trim() == url) {
      setState(() {
        _bytes = extracted;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_bytes != null)
          Image.memory(
            _bytes!,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          )
        else
          Container(color: const Color(0xFF0F172A)),
        // Subtle dark scrim so the play badge stays crisp over bright frames
        Container(
          color: Colors.black.withValues(alpha: _bytes != null ? 0.25 : 0.0),
        ),
        Center(
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.cyan,
                  ),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: widget.playIconSize,
                      ),
                    ),
                    if (widget.showVideoLabel && _bytes == null) ...[
                      const SizedBox(height: 3),
                      Text(
                        'VIDEO',
                        style: AppColors.geistBold(7.5).copyWith(color: Colors.white),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
