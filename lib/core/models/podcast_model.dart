import 'package:dream_community_app/core/config/api_config.dart';

class PodcastModel {
  final int id;
  final String title;
  final String slug;
  final String? description;
  final int? episodeNumber;
  final int? seasonNumber;
  final int? durationSeconds;
  final String? audioUrl;
  final String? videoUrl;
  final String? captionsUrl;
  final String? thumbnailUrl;
  final String? guestName;
  final String? guestTitle;
  final List<String>? tags;
  final String status;
  final bool earlyAccessEnabled;
  final String? earlyAccessUntil;
  final String? publishedAt;
  final String? createdAt;

  PodcastModel({
    required this.id,
    required this.title,
    required this.slug,
    this.description,
    this.episodeNumber,
    this.seasonNumber,
    this.durationSeconds,
    this.audioUrl,
    this.videoUrl,
    this.captionsUrl,
    this.thumbnailUrl,
    this.guestName,
    this.guestTitle,
    this.tags,
    this.status = 'draft',
    this.earlyAccessEnabled = false,
    this.earlyAccessUntil,
    this.publishedAt,
    this.createdAt,
  });

  factory PodcastModel.fromJson(Map<String, dynamic> json) {
    return PodcastModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      slug: json['slug'] ?? '',
      description: json['description'],
      episodeNumber: json['episode_number'],
      seasonNumber: json['season_number'],
      durationSeconds: json['duration_seconds'],
      audioUrl: _resolveUrl(json['audio_url']),
      videoUrl: _resolveUrl(json['video_url']),
      captionsUrl: _resolveUrl(json['captions_url']),
      thumbnailUrl: _resolveUrl(json['thumbnail_url']),
      guestName: json['guest_name'],
      guestTitle: json['guest_title'],
      tags: json['tags'] != null ? List<String>.from(json['tags']) : null,
      status: json['status'] ?? 'draft',
      earlyAccessEnabled: json['early_access_enabled'] == true ||
          json['early_access_enabled'] == 1 ||
          json['early_access_enabled'] == '1',
      earlyAccessUntil: json['early_access_until'],
      publishedAt: json['published_at'],
      createdAt: json['created_at'],
    );
  }

  static String? _resolveUrl(String? path) => ApiConfig.resolveUrl(path);

  String get durationFormatted {
    if (durationSeconds == null) return '';
    final m = durationSeconds! ~/ 60;
    final s = durationSeconds! % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String get seasonEpisode {
    if (seasonNumber != null && episodeNumber != null) {
      return 'S$seasonNumber E$episodeNumber';
    }
    if (episodeNumber != null) return 'E$episodeNumber';
    return '';
  }

  /// Parsed release timestamp for latest-to-oldest sorting & early access checks.
  DateTime get releaseDate =>
      DateTime.tryParse(publishedAt ?? '') ??
      DateTime.tryParse(createdAt ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);

  /// True ONLY when Super Admin explicitly enabled 3-Day Early Access and the window has not expired.
  bool get isEarlyAccessWindow {
    if (!earlyAccessEnabled) return false;
    final until = DateTime.tryParse(earlyAccessUntil ?? '');
    if (until != null) {
      return DateTime.now().toUtc().isBefore(until.toUtc());
    }
    final dt = DateTime.tryParse(publishedAt ?? '') ?? DateTime.tryParse(createdAt ?? '');
    if (dt == null) return false;
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    return !diff.isNegative && diff < const Duration(days: 3);
  }

  String get earlyAccessCountdownLabel {
    final until = DateTime.tryParse(earlyAccessUntil ?? '');
    final unlockAt = until?.toUtc() ??
        (DateTime.tryParse(publishedAt ?? '') ?? DateTime.tryParse(createdAt ?? ''))
            ?.toUtc()
            .add(const Duration(days: 3));
    if (unlockAt == null) return 'EARLY ACCESS';
    final remaining = unlockAt.difference(DateTime.now().toUtc());
    if (remaining.inDays >= 1) return '${remaining.inDays}D LEFT';
    if (remaining.inHours >= 1) return '${remaining.inHours}H LEFT';
    return 'SOON';
  }
}
