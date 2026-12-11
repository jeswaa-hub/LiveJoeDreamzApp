import 'package:dio/dio.dart';
import 'package:dream_community_app/core/api/dio_client.dart';
import 'package:dream_community_app/core/api/api_endpoints.dart';
import 'package:dream_community_app/core/config/api_config.dart';

class NewsletterEditionModel {
  final int id;
  final String title;
  final String? summary;
  final String issueDateLabel;
  final String? coverUrl;
  final List<String> imageUrls;

  NewsletterEditionModel({
    required this.id,
    required this.title,
    this.summary,
    required this.issueDateLabel,
    this.coverUrl,
    required this.imageUrls,
  });

  factory NewsletterEditionModel.fromJson(Map<String, dynamic> json) {
    final rawUrls = json['image_urls'];
    final urls = rawUrls is List
        ? rawUrls
            .map((e) => ApiConfig.resolveUrl(e.toString()) ?? e.toString())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    final resolvedCover = ApiConfig.resolveUrl(json['cover_url'] as String?);

    return NewsletterEditionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] as String?) ?? 'Newsletter Edition',
      summary: json['summary'] as String?,
      issueDateLabel: (json['issue_date_label'] as String?) ?? (json['issue_date'] as String?) ?? '',
      coverUrl: (resolvedCover != null && resolvedCover.isNotEmpty)
          ? resolvedCover
          : (urls.isNotEmpty ? urls.first : null),
      imageUrls: urls,
    );
  }
}

class NewsletterService {
  final Dio _dio = DioClient().dio;

  Future<List<NewsletterEditionModel>> fetchEditions() async {
    try {
      final response = await _dio.get(ApiEndpoints.newsletterEditions);
      final data = response.data;
      if (data is Map && data['editions'] is List) {
        return (data['editions'] as List)
            .whereType<Map>()
            .map((e) => NewsletterEditionModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<String?> subscribe({required String email, required String phone}) async {
    try {
      final response = await _dio.post(ApiEndpoints.newsletterSubscribe, data: {
        'email': email,
        'phone': phone,
      });
      return response.data['message'] as String?;
    } on DioException catch (e) {
      return e.response?.data?['message'] ?? 'Subscription failed. Please try again.';
    } catch (e) {
      return 'Subscription failed. Please try again.';
    }
  }
}
