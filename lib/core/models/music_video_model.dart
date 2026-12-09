import 'package:dream_community_app/core/config/api_config.dart';

class MusicVideoModel {
  final int id;
  final String title;
  final String slug;
  final String artistName;
  final String? description;
  final String? videoUrl;
  final String? thumbnailUrl;
  final int? durationSeconds;
  final String status;
  final bool featured;
  final String? publishedAt;
  final String? createdAt;

  MusicVideoModel({
    required this.id,
    required this.title,
    required this.slug,
    this.artistName = 'Joe Dreamz',
    this.description,
    this.videoUrl,
    this.thumbnailUrl,
    this.durationSeconds,
    this.status = 'published',
    this.featured = false,
    this.publishedAt,
    this.createdAt,
  });

  factory MusicVideoModel.fromJson(Map<String, dynamic> json) {
    return MusicVideoModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      title: json['title'] ?? '',
      slug: json['slug'] ?? '',
      artistName: json['artist_name'] ?? 'Joe Dreamz',
      description: json['description'],
      videoUrl: ApiConfig.resolveUrl(json['video_url']),
      thumbnailUrl: ApiConfig.resolveUrl(json['thumbnail_url']),
      durationSeconds: json['duration_seconds'] is int
          ? json['duration_seconds']
          : int.tryParse(json['duration_seconds']?.toString() ?? '0'),
      status: json['status'] ?? 'published',
      featured: json['featured'] == true || json['featured'] == 1 || json['featured'] == '1',
      publishedAt: json['published_at'],
      createdAt: json['created_at'],
    );
  }

  String get formattedDuration {
    if (durationSeconds == null || durationSeconds! <= 0) return '3:45';
    final minutes = durationSeconds! ~/ 60;
    final seconds = durationSeconds! % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// Parsed release timestamp for latest-to-oldest sorting & early access checks.
  DateTime get releaseDate =>
      DateTime.tryParse(publishedAt ?? '') ??
      DateTime.tryParse(createdAt ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);

  /// True while this release is inside the 3-day Member Early Access window.
  bool get isEarlyAccessWindow {
    final dt = DateTime.tryParse(publishedAt ?? '') ?? DateTime.tryParse(createdAt ?? '');
    if (dt == null) return false;
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    return !diff.isNegative && diff < const Duration(days: 3);
  }

  String get earlyAccessCountdownLabel {
    final dt = DateTime.tryParse(publishedAt ?? '') ?? DateTime.tryParse(createdAt ?? '');
    if (dt == null) return 'EARLY ACCESS';
    final unlockAt = dt.toUtc().add(const Duration(days: 3));
    final remaining = unlockAt.difference(DateTime.now().toUtc());
    if (remaining.inDays >= 1) return '${remaining.inDays}D LEFT';
    if (remaining.inHours >= 1) return '${remaining.inHours}H LEFT';
    return 'SOON';
  }
}

