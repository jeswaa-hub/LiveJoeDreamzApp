import 'package:dio/dio.dart';
import 'package:dream_community_app/core/api/dio_client.dart';
import 'package:dream_community_app/core/api/api_endpoints.dart';
import 'package:dream_community_app/core/models/music_video_model.dart';

class MusicVideoService {
  final Dio _dio = DioClient().dio;

  Future<List<MusicVideoModel>> getMusicVideos() async {
    try {
      final response = await _dio.get(ApiEndpoints.musicVideos);
      final raw = response.data;
      final data = raw is Map ? (raw['data'] ?? raw['videos'] ?? raw['items'] ?? raw) : raw;
      if (data is List && data.isNotEmpty) {
        return data.map((j) => MusicVideoModel.fromJson(j as Map<String, dynamic>)).toList();
      }
    } catch (_) {
      // Fallback to sample items if backend not yet loaded or offline
    }
    return _getFallbackVideos();
  }

  Future<MusicVideoModel?> getMusicVideo(String slug) async {
    try {
      final response = await _dio.get('${ApiEndpoints.musicVideos}/$slug');
      final raw = response.data;
      return MusicVideoModel.fromJson(raw is Map ? (raw['data'] ?? raw) : raw);
    } catch (_) {
      return null;
    }
  }

  List<MusicVideoModel> _getFallbackVideos() {
    return [
      MusicVideoModel(
        id: 1,
        title: 'Live Your Dreams (Official Anthem)',
        slug: 'live-your-dreams-anthem',
        artistName: 'Joe Dreamz',
        description: 'The official high-energy anthem inspiring youth to pursue greatness and live their dreams every single day.',
        durationSeconds: 228,
        thumbnailUrl: null,
        videoUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
        featured: true,
        publishedAt: '2026-10-15',
      ),
      MusicVideoModel(
        id: 2,
        title: 'Dream Big, Stand Tall',
        slug: 'dream-big-stand-tall',
        artistName: 'Joe Dreamz',
        description: 'Empowerment track dedicated to the youth and students overcoming adversity in school and life.',
        durationSeconds: 194,
        thumbnailUrl: null,
        videoUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
        featured: false,
        publishedAt: '2026-09-28',
      ),
      MusicVideoModel(
        id: 3,
        title: 'Unstoppable Momentum',
        slug: 'unstoppable-momentum',
        artistName: 'Joe Dreamz',
        description: 'A dynamic visual and musical journey emphasizing consistency, discipline, and daily execution.',
        durationSeconds: 215,
        thumbnailUrl: null,
        videoUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
        featured: false,
        publishedAt: '2026-08-14',
      ),
      MusicVideoModel(
        id: 4,
        title: 'Destination Greatness',
        slug: 'destination-greatness',
        artistName: 'Joe Dreamz',
        description: 'Celebrating breakthroughs, community spirit, and the 5 Pillars of the D.R.E.A.M. movement.',
        durationSeconds: 182,
        thumbnailUrl: null,
        videoUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
        featured: false,
        publishedAt: '2026-07-22',
      ),
    ];
  }
}

