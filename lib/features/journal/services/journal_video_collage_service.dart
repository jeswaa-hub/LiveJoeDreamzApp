import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dream_community_app/core/models/journal_entry_model.dart';

enum CollageTemplateStyle {
  editorial(
    id: 'editorial',
    label: 'Editorial',
    subtitle: 'Full-bleed Reel',
  ),
  film35mm(
    id: 'film35mm',
    label: '35mm Film',
    subtitle: 'Cinema Strip',
  ),
  scrapbook(
    id: 'scrapbook',
    label: 'Scrapbook',
    subtitle: 'Torn Collage',
  );

  final String id;
  final String label;
  final String subtitle;

  const CollageTemplateStyle({
    required this.id,
    required this.label,
    required this.subtitle,
  });
}

enum CollageResolution {
  saver480p(
    label: '480p',
    subtitle: 'Fastest',
    width: 540,
    height: 960,
    bitrate: 1800000,
    fps: 24,
  ),
  standard720p(
    label: '720p',
    subtitle: 'Recommended',
    width: 720,
    height: 1280,
    bitrate: 3500000,
    fps: 24,
  ),
  hd1080p(
    label: '1080p',
    subtitle: 'HD',
    width: 1080,
    height: 1920,
    bitrate: 6000000,
    fps: 24,
  );

  final String label;
  final String subtitle;
  final int width;
  final int height;
  final int bitrate;
  final int fps;

  const CollageResolution({
    required this.label,
    required this.subtitle,
    required this.width,
    required this.height,
    required this.bitrate,
    required this.fps,
  });
}

class JournalVideoCollageService {
  static const MethodChannel _channel =
      MethodChannel('com.livejoedreamz.dreamcommunity/video_collage');

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 2),
    ),
  );

  CancelToken? _downloadCancelToken;
  bool _isCancelled = false;

  /// Builds the list of populated letter scenes for UI summary & encoding.
  static List<Map<String, dynamic>> buildSceneDescriptors(JournalEntryModel entry) {
    final definitions = <({
      String key,
      String letter,
      String title,
      int accentColor,
      String? text,
    })>[
      (key: 'dream', letter: 'DREAM', title: 'My Dream', accentColor: 0xFFF5C451, text: entry.dream),
      (key: 'destination', letter: 'D', title: 'Destination', accentColor: 0xFFFACC15, text: entry.destination),
      (key: 'reason', letter: 'R', title: 'Reason', accentColor: 0xFFFFABF0, text: entry.reason),
      (key: 'energy', letter: 'E', title: 'Energy', accentColor: 0xFF00DBE9, text: entry.energy),
      (key: 'amigos', letter: 'A', title: 'Amigos', accentColor: 0xFFF59E0B, text: entry.amigos),
      (key: 'mindset', letter: 'M', title: 'Mindset', accentColor: 0xFF38BDF8, text: entry.mindset),
    ];

    const knownLetterFields = {'destination', 'reason', 'energy', 'amigos', 'mindset'};
    final scenes = <Map<String, dynamic>>[];
    for (final def in definitions) {
      final caption = (def.text ?? '').trim();
      final mediaForLetter = entry.media.where((m) {
        if (def.key == 'dream') {
          return m.fieldName == 'dream' || !knownLetterFields.contains(m.fieldName);
        }
        return m.fieldName == def.key;
      }).toList();
      if (caption.isEmpty && mediaForLetter.isEmpty) continue;

      final images = mediaForLetter.where((m) => !m.isVideo).map((m) => m.fileUrl).toList();
      final videos = mediaForLetter.where((m) => m.isVideo).map((m) => m.fileUrl).toList();

      scenes.add({
        'key': def.key,
        'letter': def.letter,
        'title': def.title,
        'accentColor': def.accentColor,
        'caption': caption,
        'imageUrls': images,
        'videoUrls': videos,
      });
    }

    // Include any unmapped legacy media into DREAM scene if scenes ended up empty
    if (scenes.isEmpty) {
      final images = entry.media.where((m) => !m.isVideo).map((m) => m.fileUrl).toList();
      final videos = entry.media.where((m) => m.isVideo).map((m) => m.fileUrl).toList();
      scenes.add({
        'key': 'dream',
        'letter': 'DREAM',
        'title': 'D.R.E.A.M Journal',
        'accentColor': 0xFF00DBE9,
        'caption': entry.displayTitle,
        'imageUrls': images,
        'videoUrls': videos,
      });
    }

    return scenes;
  }

  Future<void> cancel() async {
    _isCancelled = true;
    _downloadCancelToken?.cancel('Cancelled by user');
    try {
      await _channel.invokeMethod('cancelRender');
    } catch (_) {}
  }

  /// Downloads entry media to temp storage, compiles hardware-accelerated 9:16 H.264 MP4,
  /// and returns the resulting MP4 file path.
  Future<File> exportVideoCollage({
    required JournalEntryModel entry,
    required CollageResolution resolution,
    CollageTemplateStyle templateStyle = CollageTemplateStyle.editorial,
    required String dateLabel,
    required void Function(double progress, String stage) onProgress,
  }) async {
    _isCancelled = false;
    _downloadCancelToken = CancelToken();

    final tempDir = await getTemporaryDirectory();
    final workDir = Directory(
      '${tempDir.path}/dream_collage_${entry.id}_${DateTime.now().millisecondsSinceEpoch}',
    );
    await workDir.create(recursive: true);

    final outputPath =
        '${tempDir.path}/dream_journal_${entry.id}_${resolution.label}_${DateTime.now().millisecondsSinceEpoch}.mp4';

    try {
      final descriptors = buildSceneDescriptors(entry);

      // Count downloadable assets (cap 4 images + 2 videos per letter for speed & stability)
      final downloadQueue = <({int sceneIdx, bool isVideo, String url})>[];
      for (int i = 0; i < descriptors.length; i++) {
        final imgs = (descriptors[i]['imageUrls'] as List<String>).take(4);
        final vids = (descriptors[i]['videoUrls'] as List<String>).take(2);
        for (final u in imgs) {
          downloadQueue.add((sceneIdx: i, isVideo: false, url: u));
        }
        for (final u in vids) {
          downloadQueue.add((sceneIdx: i, isVideo: true, url: u));
        }
      }

      final sceneImagePaths = List.generate(descriptors.length, (_) => <String>[]);
      final sceneVideoPaths = List.generate(descriptors.length, (_) => <String>[]);

      // Phase 1: Download remote media (0% -> 25%)
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? prefs.getString('token');
      final downloadHeaders = <String, dynamic>{
        'Accept': '*/*',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      if (downloadQueue.isNotEmpty) {
        for (int i = 0; i < downloadQueue.length; i++) {
          if (_isCancelled) throw Exception('Export cancelled');
          final item = downloadQueue[i];
          final ext = item.isVideo ? 'mp4' : 'jpg';
          final localPath = '${workDir.path}/asset_${item.sceneIdx}_$i.$ext';
          final stage = 'Preparing media (${i + 1}/${downloadQueue.length})...';
          onProgress((i / downloadQueue.length) * 0.25, stage);

          try {
            // /media-stream/ only serves 1MB HTTP 206 chunks; use /uploads/ to download the complete MP4 file!
            final downloadUrl = item.isVideo && item.url.contains('/media-stream/')
                ? item.url.replaceFirst('/media-stream/', '/uploads/')
                : item.url;

            await _dio.download(
              downloadUrl,
              localPath,
              options: Options(headers: downloadHeaders, followRedirects: true),
              cancelToken: _downloadCancelToken,
              onReceiveProgress: (rec, tot) {
                if (tot > 0 && !_isCancelled) {
                  final fileFrac = (rec / tot).clamp(0.0, 1.0);
                  final overall = ((i + fileFrac) / downloadQueue.length) * 0.25;
                  onProgress(overall, stage);
                }
              },
            );
            final downloadedFile = File(localPath);
            if (await downloadedFile.exists() && await downloadedFile.length() > 100) {
              debugPrint('[DreamCollage] Downloaded ${item.isVideo ? "VIDEO" : "IMAGE"} (${await downloadedFile.length()} bytes): $downloadUrl');
              if (item.isVideo) {
                sceneVideoPaths[item.sceneIdx].add(localPath);
              } else {
                sceneImagePaths[item.sceneIdx].add(localPath);
              }
            } else {
              debugPrint('[DreamCollage] Downloaded file empty/invalid: ${item.url}');
            }
          } on DioException catch (e) {
            if (CancelToken.isCancel(e)) {
              throw Exception('Export cancelled');
            }
            debugPrint('[DreamCollage] Download failed (${e.response?.statusCode}): ${item.url} -> ${e.message}');
          }
        }
      }

      if (_isCancelled) throw Exception('Export cancelled');
      onProgress(0.26, 'Starting ${resolution.label} video render...');

      // Listen for native encoding progress (25% -> 100%)
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onProgress' && call.arguments is Map) {
          final map = Map<String, dynamic>.from(call.arguments as Map);
          final nativeProg = (map['progress'] as num?)?.toDouble() ?? 0.0;
          final stage = (map['stage'] as String?) ?? 'Rendering video...';
          onProgress(0.25 + (nativeProg.clamp(0.0, 1.0) * 0.75), stage);
        }
      });

      final nativeScenes = <Map<String, dynamic>>[];
      for (int i = 0; i < descriptors.length; i++) {
        nativeScenes.add({
          'letter': descriptors[i]['letter'],
          'title': descriptors[i]['title'],
          'accentColor': descriptors[i]['accentColor'],
          'caption': descriptors[i]['caption'],
          'imagePaths': sceneImagePaths[i],
          'videoPaths': sceneVideoPaths[i],
        });
      }

      final renderedPath = await _channel.invokeMethod<String>('renderCollage', {
        'outputPath': outputPath,
        'width': resolution.width,
        'height': resolution.height,
        'fps': resolution.fps,
        'bitrate': resolution.bitrate,
        'dateLabel': dateLabel,
        'templateStyle': templateStyle.id,
        'scenes': nativeScenes,
      });

      if (_isCancelled || renderedPath == null || renderedPath.isEmpty) {
        throw Exception('Export cancelled');
      }

      final outFile = File(renderedPath);
      if (!await outFile.exists()) {
        throw Exception('Rendered MP4 file not found');
      }
      onProgress(1.0, 'Ready to share!');
      return outFile;
    } finally {
      _channel.setMethodCallHandler(null);
      try {
        if (await workDir.exists()) {
          await workDir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }
}
