import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dream_community_app/core/config/api_config.dart';

/// Resilient Network Image widget with memory + persistent disk cache,
/// HTTP keep-alive/HTTP2 multiplexing, deduplicated in-flight requests,
/// and silent background prefetching.
class DreamNetworkImage extends StatefulWidget {
  final String? imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final int? cacheHeight;
  final Widget Function(BuildContext)? placeholder;
  final BorderRadius? borderRadius;

  const DreamNetworkImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.placeholder,
    this.borderRadius,
  });

  // Shared in-memory cache across the app session
  static final Map<String, Uint8List> _memoryCache = {};
  static final Map<String, Future<Uint8List?>> _inflight = {};
  static Directory? _cacheDir;

  // Dedicated Dio instance with HTTP keep-alive (never forces Connection: close
  // and never triggers global API offline banners on slow image downloads)
  static final Dio _imageDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 18),
      headers: const {
        'Accept': 'image/*,*/*',
      },
    ),
  );

  static String _diskKey(String url) => url.hashCode.toUnsigned(32).toRadixString(16);

  static Future<File?> _getDiskFile(String url) async {
    try {
      if (_cacheDir == null) {
        final tmp = await getTemporaryDirectory();
        final dir = Directory('${tmp.path}/dream_img_cache');
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        _cacheDir = dir;
      }
      return File('${_cacheDir!.path}/${_diskKey(url)}.img');
    } catch (_) {
      return null;
    }
  }

  /// Silently prefetch a batch of image URLs into memory & disk cache.
  static Future<void> prefetchAll(Iterable<String?> urls, {int maxConcurrent = 3}) async {
    final queue = urls
        .where((u) => u != null && u.trim().isNotEmpty)
        .map((u) => ApiConfig.resolveUrl(u!.trim()) ?? u.trim())
        .where((u) => !_memoryCache.containsKey(u))
        .toSet()
        .toList();

    for (int i = 0; i < queue.length; i += maxConcurrent) {
      final batch = queue.skip(i).take(maxConcurrent);
      await Future.wait(batch.map((url) => _fetchOrLoad(url)));
    }
  }

  static Future<Uint8List?> _fetchOrLoad(String url) async {
    if (_memoryCache.containsKey(url)) return _memoryCache[url];
    if (_inflight.containsKey(url)) return _inflight[url];

    final future = _loadDiskOrNetwork(url);
    _inflight[url] = future;
    try {
      return await future;
    } finally {
      _inflight.remove(url);
    }
  }

  static Future<Uint8List?> _loadDiskOrNetwork(String url) async {
    // 1. Check persistent disk cache first (instant hit across app restarts)
    try {
      final file = await _getDiskFile(url);
      if (file != null && await file.exists()) {
        final diskBytes = await file.readAsBytes();
        if (diskBytes.isNotEmpty) {
          _memoryCache[url] = diskBytes;
          return diskBytes;
        }
      }
    } catch (_) {}

    // 2. Fetch over keep-alive HTTP/2 connection
    final candidates = <String>[url];
    if (url.contains(':8001/uploads/')) {
      candidates.add(url.replaceFirst(':8001/uploads/', '/JoeDreamzWeek-Website/joedreamz/public/uploads/'));
    }

    for (final candidate in candidates) {
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          final response = await _imageDio.get<List<int>>(
            candidate,
            options: Options(responseType: ResponseType.bytes),
          );

          if (response.data != null && response.data!.isNotEmpty) {
            final bytes = Uint8List.fromList(response.data!);
            _memoryCache[url] = bytes;
            if (candidate != url) {
              _memoryCache[candidate] = bytes;
            }
            // Persist to disk cache asynchronously
            _getDiskFile(url).then((file) async {
              if (file != null) {
                try {
                  await file.writeAsBytes(bytes, flush: true);
                } catch (_) {}
              }
            });
            return bytes;
          }
        } catch (e) {
          if (attempt == 0) {
            await Future.delayed(const Duration(milliseconds: 180));
          } else {
            debugPrint('[DREAM IMAGE LOAD FAILED] $candidate: $e');
          }
        }
      }
    }
    return null;
  }

  @override
  State<DreamNetworkImage> createState() => _DreamNetworkImageState();
}

class _DreamNetworkImageState extends State<DreamNetworkImage> {
  Uint8List? _bytes;
  bool _isLoading = false;
  String? _resolvedUrl;

  @override
  void initState() {
    super.initState();
    _resolveAndLoad();
  }

  @override
  void didUpdateWidget(covariant DreamNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _resolveAndLoad();
    }
  }

  void _resolveAndLoad() {
    final raw = widget.imageUrl;
    if (raw == null || raw.trim().isEmpty) {
      setState(() {
        _bytes = null;
        _isLoading = false;
        _resolvedUrl = null;
      });
      return;
    }

    final resolved = ApiConfig.resolveUrl(raw.trim()) ?? raw.trim();
    _resolvedUrl = resolved;

    // Check memory cache first (synchronous instant hit)
    if (DreamNetworkImage._memoryCache.containsKey(resolved)) {
      _bytes = DreamNetworkImage._memoryCache[resolved];
      _isLoading = false;
      return;
    }

    _fetchBytes(resolved);
  }

  Future<void> _fetchBytes(String url) async {
    setState(() => _isLoading = true);
    try {
      final data = await DreamNetworkImage._fetchOrLoad(url);
      if (mounted && _resolvedUrl == url) {
        setState(() {
          _bytes = data;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted && _resolvedUrl == url) {
        setState(() {
          _bytes = null;
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildPlaceholder(BuildContext context) {
    if (widget.placeholder != null) {
      return widget.placeholder!(context);
    }
    return Container(
      width: widget.width,
      height: widget.height,
      color: Colors.white.withValues(alpha: 0.02),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (_bytes != null) {
      content = Image.memory(
        _bytes!,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
        cacheWidth: widget.cacheWidth,
        cacheHeight: widget.cacheHeight,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildPlaceholder(context),
      );
    } else if (_isLoading) {
      content = _buildPlaceholder(context);
    } else if (_resolvedUrl != null && _resolvedUrl!.isNotEmpty) {
      content = Image.network(
        _resolvedUrl!,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
        cacheWidth: widget.cacheWidth,
        cacheHeight: widget.cacheHeight,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return _buildPlaceholder(context);
        },
        errorBuilder: (context, error, stackTrace) => _buildPlaceholder(context),
      );
    } else {
      content = _buildPlaceholder(context);
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: content,
      );
    }

    return content;
  }
}
