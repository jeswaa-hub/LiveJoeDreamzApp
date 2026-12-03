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
      if (data is List) {
        return data.map((j) => MusicVideoModel.fromJson(j as Map<String, dynamic>)).toList();
      }
    } catch (_) {
      // Return empty list rather than dummy placeholder data
    }
    return [];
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
}

