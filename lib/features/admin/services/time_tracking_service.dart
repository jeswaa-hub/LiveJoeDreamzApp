import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dream_community_app/core/api/api_endpoints.dart';
import 'package:dream_community_app/core/api/dio_client.dart';
import 'package:dream_community_app/core/models/time_tracking_model.dart';

class TimeTrackingService {
  final Dio _dio = DioClient().dio;

  Future<TimeTrackingStatusModel?> getStatus() async {
    try {
      final response = await _dio.get(ApiEndpoints.timeTrackingStatus);
      if (response.statusCode == 200 && response.data != null) {
        return TimeTrackingStatusModel.fromJson(Map<String, dynamic>.from(response.data));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> clockIn({
    int? projectId,
    String? shiftNote,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.timeTrackingClockIn,
        data: {
          'project_id': ?projectId,
          if (shiftNote != null && shiftNote.trim().isNotEmpty) 'shift_note': shiftNote.trim(),
        },
      );
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Timer started!',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to clock in.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> startBreak() async {
    try {
      final response = await _dio.post(ApiEndpoints.timeTrackingBreakStart);
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Break started.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to start break.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> resumeWork() async {
    try {
      final response = await _dio.post(ApiEndpoints.timeTrackingBreakResume);
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Work timer resumed.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to resume work.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> updateShiftNote(String shiftNote) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.timeTrackingShiftNote,
        data: {'shift_note': shiftNote.trim()},
      );
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Shift note saved.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to save shift note.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> clockOutAndSubmitEod({
    required String tasksCompleted,
    String? tasksInProgress,
    String? blockers,
    String? tomorrowPlan,
    String? shiftNote,
    List<XFile>? photos,
  }) async {
    try {
      final formMap = <String, dynamic>{
        'tasks_completed': tasksCompleted.trim(),
        if (tasksInProgress != null && tasksInProgress.trim().isNotEmpty)
          'tasks_in_progress': tasksInProgress.trim(),
        if (blockers != null && blockers.trim().isNotEmpty)
          'blockers': blockers.trim(),
        if (tomorrowPlan != null && tomorrowPlan.trim().isNotEmpty)
          'tomorrow_plan': tomorrowPlan.trim(),
        if (shiftNote != null && shiftNote.trim().isNotEmpty)
          'shift_note': shiftNote.trim(),
      };

      if (photos != null && photos.isNotEmpty) {
        final photoFiles = <MultipartFile>[];
        for (final xfile in photos) {
          final bytes = await xfile.readAsBytes();
          final name = xfile.name.isNotEmpty ? xfile.name : 'proof.jpg';
          photoFiles.add(MultipartFile.fromBytes(bytes, filename: name));
        }
        formMap['work_photos[]'] = photoFiles;
      }

      final response = await _dio.post(
        ApiEndpoints.timeTrackingClockOut,
        data: FormData.fromMap(formMap),
      );

      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'EOD Report submitted!',
      };
    } on DioException catch (e) {
      String msg = e.response?.data?['message'] ?? 'Failed to submit EOD report.';
      final errors = e.response?.data?['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          msg = first.first.toString();
        }
      }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> updateStaffLimits({
    required dynamic userId,
    required int weeklyHoursLimit,
    required bool allowOvertime,
    int? shiftReminderHours,
    int? maxShiftHours,
    List<int>? assignedProjectIds,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.timeTrackingStaffLimits(userId),
        data: {
          'weekly_hours_limit': weeklyHoursLimit,
          'allow_overtime': allowOvertime,
          'shift_reminder_hours': ?shiftReminderHours,
          'max_shift_hours': ?maxShiftHours,
          'assigned_project_ids': ?assignedProjectIds,
        },
      );
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Staff time limits updated.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to update staff limits.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> createProject({
    required String name,
    String color = '#00dbe9',
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.timeTrackingProjects,
        data: {
          'name': name.trim(),
          'color': color,
        },
      );
      return {
        'success': response.statusCode == 201 || response.statusCode == 200,
        'message': response.data?['message'] ?? 'Project created.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to create project.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<EodReportsPageModel?> getEodReports({
    int? userId,
    String dateView = 'all',
    String? date,
    String? search,
    int page = 1,
  }) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.timeTrackingEodReports,
        queryParameters: {
          'user_id': ?userId,
          'date_view': dateView,
          if (date != null && date.isNotEmpty) 'date': date,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          'page': page,
          'per_page': 25,
        },
      );
      if (response.statusCode == 200 && response.data != null) {
        return EodReportsPageModel.fromJson(Map<String, dynamic>.from(response.data));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<EodReportModel?> getEodReportById(int id) async {
    try {
      final response = await _dio.get(ApiEndpoints.timeTrackingEodReport(id));
      if (response.statusCode == 200 && response.data?['report'] != null) {
        return EodReportModel.fromJson(Map<String, dynamic>.from(response.data['report']));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> markEodReviewed(int id) async {
    try {
      final response = await _dio.post(ApiEndpoints.timeTrackingEodReview(id));
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Marked as reviewed.',
        'report': response.data?['report'] != null
            ? EodReportModel.fromJson(Map<String, dynamic>.from(response.data['report']))
            : null,
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to mark report reviewed.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> deleteEodReport(int id) async {
    try {
      final response = await _dio.delete(ApiEndpoints.timeTrackingEodReport(id));
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Report deleted.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to delete EOD report.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> forceClockOut(int logId) async {
    try {
      final response = await _dio.post(ApiEndpoints.timeTrackingForceClockOut(logId));
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Force clocked out.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to force clock out.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<List<TimeTrackingProjectModel>> getManageProjects() async {
    try {
      final response = await _dio.get(ApiEndpoints.timeTrackingProjects);
      if (response.statusCode == 200 && response.data?['projects'] is List) {
        return (response.data['projects'] as List)
            .map((e) => TimeTrackingProjectModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> updateProject({
    required int id,
    String? name,
    String? color,
    bool? isActive,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.timeTrackingProject(id),
        data: {
          if (name != null) 'name': name.trim(),
          'color': ?color,
          'is_active': ?isActive,
        },
      );
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Project updated.',
      };
    } on DioException catch (e) {
      String msg = e.response?.data?['message'] ?? 'Failed to update project.';
      final errors = e.response?.data?['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) msg = first.first.toString();
      }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> deleteProject(int id) async {
    try {
      final response = await _dio.delete(ApiEndpoints.timeTrackingProject(id));
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Project deleted.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to delete project.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<WeeklyTimesheetModel?> getWeeklyTimesheet({String? weekDate}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.timeTrackingWeeklyTimesheet,
        queryParameters: {'week_date': ?weekDate},
      );
      if (response.statusCode == 200 && response.data != null) {
        return WeeklyTimesheetModel.fromJson(Map<String, dynamic>.from(response.data));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> storeManualTime({
    required int userId,
    required String date,
    required int projectId,
    required String clockIn,
    required String clockOut,
    int breakMinutes = 0,
    String? shiftNote,
    String? tasksCompleted,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.timeTrackingManualTime,
        data: {
          'user_id': userId,
          'date': date,
          'project_id': projectId,
          'clock_in': clockIn,
          'clock_out': clockOut,
          'break_minutes': breakMinutes,
          if (shiftNote != null && shiftNote.trim().isNotEmpty) 'shift_note': shiftNote.trim(),
          if (tasksCompleted != null && tasksCompleted.trim().isNotEmpty)
            'tasks_completed': tasksCompleted.trim(),
        },
      );
      return {
        'success': response.statusCode == 201 || response.statusCode == 200,
        'message': response.data?['message'] ?? 'Manual shift saved.',
      };
    } on DioException catch (e) {
      String msg = e.response?.data?['message'] ?? 'Failed to save manual time.';
      final errors = e.response?.data?['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) msg = first.first.toString();
      }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> updateTimeLog({
    required int logId,
    required String clockIn,
    String? clockOut,
    int breakMinutes = 0,
    int? projectId,
    String? editReason,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.timeTrackingLog(logId),
        data: {
          'clock_in': clockIn,
          'clock_out': ?clockOut,
          'break_minutes': breakMinutes,
          'project_id': ?projectId,
          if (editReason != null && editReason.trim().isNotEmpty) 'edit_reason': editReason.trim(),
        },
      );
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Time log updated.',
      };
    } on DioException catch (e) {
      String msg = e.response?.data?['message'] ?? 'Failed to update time log.';
      final errors = e.response?.data?['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) msg = first.first.toString();
      }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<MonthlyTimesheetModel?> getMonthlyTimesheet({String? monthDate}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.timeTrackingMonthlyTimesheet,
        queryParameters: {'month_date': ?monthDate},
      );
      if (response.statusCode == 200 && response.data != null) {
        return MonthlyTimesheetModel.fromJson(Map<String, dynamic>.from(response.data));
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
