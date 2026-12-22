import 'package:flutter/material.dart';
import 'package:dream_community_app/shared/widgets/video_detail_screen.dart';

class PodcastDetailScreen extends StatelessWidget {
  final String title;
  final String guest;
  final String? description;
  final String videoUrl;
  final String? captionsUrl;
  final String? thumbnailUrl;
  final List<Map<String, dynamic>>? moreVideos;
  final int videoId;

  const PodcastDetailScreen({
    super.key,
    required this.title,
    required this.guest,
    this.description,
    required this.videoUrl,
    this.captionsUrl,
    this.thumbnailUrl,
    this.moreVideos,
    required this.videoId,
  });

  @override
  Widget build(BuildContext context) {
    return VideoDetailScreen(
      title: title,
      subtitle: guest.isNotEmpty ? 'with $guest' : 'D.R.E.A.M. Podcast',
      description: description,
      videoUrl: videoUrl,
      captionsUrl: captionsUrl,
      thumbnailUrl: thumbnailUrl,
      moreVideos: moreVideos,
      videoType: 'podcast',
      videoId: videoId,
    );
  }
}
