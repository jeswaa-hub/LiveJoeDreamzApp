import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:dream_community_app/core/api/dio_client.dart';
import 'package:dream_community_app/core/models/journal_entry_model.dart';

class PickedMediaFile {
  final String? filePath;
  final List<int>? bytes;
  final String fileName;
  final bool isVideo;
  final String fieldName;

  PickedMediaFile({
    this.filePath,
    this.bytes,
    required this.fileName,
    this.isVideo = false,
    this.fieldName = 'dream',
  });
}

class SingleMediaUploadResult {
  final int entryId;
  final JournalEntryMediaModel media;

  SingleMediaUploadResult({
    required this.entryId,
    required this.media,
  });
}

class JournalEntryService {
  final Dio _dio = DioClient().dio;

  static final Options _uploadOptions = Options(
    sendTimeout: const Duration(minutes: 5),
    receiveTimeout: const Duration(minutes: 2),
  );

  Future<List<JournalEntryModel>> getEntries({String? search, String? filter}) async {
    try {
      final response = await _dio.get('/user/journals', queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (filter != null && filter.isNotEmpty) 'filter': filter,
      });

      final data = response.data;
      if (data['success'] == true && data['entries'] is List) {
        return (data['entries'] as List)
            .map((e) => JournalEntryModel.fromJson(e))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[JournalEntryService Error] $e');
      return [];
    }
  }

  Future<bool> toggleFavorite(int id) async {
    try {
      final response = await _dio.post('/user/journals/$id/favorite');
      return response.data['success'] == true;
    } catch (e) {
      debugPrint('[JournalEntryService toggleFavorite error] $e');
      return false;
    }
  }

  /// Upload a single compressed photo/video immediately on pick (disk-streamed, zero RAM OOM).
  Future<SingleMediaUploadResult?> uploadSingleMedia({
    int? entryId,
    required String entryDate,
    required String fieldName,
    required String filePath,
    required String fileName,
    void Function(int sent, int total)? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    try {
      final multipart = await MultipartFile.fromFile(
        filePath,
        filename: fileName,
      );

      final formData = FormData.fromMap({
        if (entryId != null) 'entry_id': entryId,
        'entry_date': entryDate,
        'field_name': fieldName,
        'file': multipart,
      });

      final response = await _dio.post(
        '/user/journals/upload-media',
        data: formData,
        options: _uploadOptions,
        onSendProgress: onSendProgress,
        cancelToken: cancelToken,
      );

      final data = response.data;
      if (data is Map && data['success'] == true && data['media'] is Map) {
        final returnedEntryId = data['entry_id'] is int
            ? data['entry_id'] as int
            : int.tryParse(data['entry_id']?.toString() ?? '0') ?? (entryId ?? 0);
        return SingleMediaUploadResult(
          entryId: returnedEntryId,
          media: JournalEntryMediaModel.fromJson(
            Map<String, dynamic>.from(data['media'] as Map),
          ),
        );
      }
      return null;
    } catch (e) {
      debugPrint('[JournalEntryService uploadSingleMedia error] $e');
      return null;
    }
  }

  Future<JournalEntryModel?> createEntry({
    required String entryDate,
    String? dream,
    String? destination,
    String? reason,
    String? energy,
    String? amigos,
    String? mindset,
    List<PickedMediaFile>? mediaFiles,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final mapData = <String, dynamic>{
        'entry_date': entryDate,
        if (dream != null) 'dream': dream,
        if (destination != null) 'destination': destination,
        if (reason != null) 'reason': reason,
        if (energy != null) 'energy': energy,
        if (amigos != null) 'amigos': amigos,
        if (mindset != null) 'mindset': mindset,
      };

      if (mediaFiles != null && mediaFiles.isNotEmpty) {
        final files = <MultipartFile>[];
        for (var i = 0; i < mediaFiles.length; i++) {
          final item = mediaFiles[i];
          if (item.filePath != null && item.filePath!.isNotEmpty) {
            files.add(await MultipartFile.fromFile(item.filePath!, filename: item.fileName));
          } else if (item.bytes != null) {
            files.add(MultipartFile.fromBytes(item.bytes!, filename: item.fileName));
          }
          mapData['media_fields[$i]'] = item.fieldName;
        }
        mapData['media[]'] = files;
      }

      final formData = FormData.fromMap(mapData);
      final response = await _dio.post(
        '/user/journals',
        data: formData,
        options: _uploadOptions,
        onSendProgress: onSendProgress,
      );

      final data = response.data;
      if (data['success'] == true && data['entry'] != null) {
        return JournalEntryModel.fromJson(data['entry']);
      }
      return null;
    } catch (e) {
      debugPrint('[JournalEntryService create error] $e');
      return null;
    }
  }

  Future<JournalEntryModel?> updateEntry({
    required int id,
    required String entryDate,
    String? dream,
    String? destination,
    String? reason,
    String? energy,
    String? amigos,
    String? mindset,
    List<PickedMediaFile>? mediaFiles,
    List<int>? deleteMediaIds,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final mapData = <String, dynamic>{
        '_method': 'PUT',
        'entry_date': entryDate,
        if (dream != null) 'dream': dream,
        if (destination != null) 'destination': destination,
        if (reason != null) 'reason': reason,
        if (energy != null) 'energy': energy,
        if (amigos != null) 'amigos': amigos,
        if (mindset != null) 'mindset': mindset,
      };

      if (mediaFiles != null && mediaFiles.isNotEmpty) {
        final files = <MultipartFile>[];
        for (var i = 0; i < mediaFiles.length; i++) {
          final item = mediaFiles[i];
          if (item.filePath != null && item.filePath!.isNotEmpty) {
            files.add(await MultipartFile.fromFile(item.filePath!, filename: item.fileName));
          } else if (item.bytes != null) {
            files.add(MultipartFile.fromBytes(item.bytes!, filename: item.fileName));
          }
          mapData['media_fields[$i]'] = item.fieldName;
        }
        mapData['media[]'] = files;
      }

      if (deleteMediaIds != null && deleteMediaIds.isNotEmpty) {
        for (int i = 0; i < deleteMediaIds.length; i++) {
          mapData['delete_media_ids[$i]'] = deleteMediaIds[i];
        }
      }

      final formData = FormData.fromMap(mapData);
      final response = await _dio.post(
        '/user/journals/$id',
        data: formData,
        options: _uploadOptions,
        onSendProgress: onSendProgress,
      );

      final data = response.data;
      if (data['success'] == true && data['entry'] != null) {
        return JournalEntryModel.fromJson(data['entry']);
      }
      return null;
    } catch (e) {
      debugPrint('[JournalEntryService update error] $e');
      return null;
    }
  }

  Future<bool> deleteEntry(int id) async {
    try {
      final response = await _dio.delete('/user/journals/$id');
      return response.data['success'] == true;
    } catch (e) {
      debugPrint('[JournalEntryService delete error] $e');
      return false;
    }
  }
}
