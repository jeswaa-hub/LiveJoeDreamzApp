import 'package:flutter/material.dart';

class TimeTrackingStatusModel {
  final int serverEpoch;
  final int localSyncEpoch;
  final bool isSuperAdmin;
  final TimeTrackingShiftModel? activeLog;
  final TimeTrackingShiftModel? pendingEodLog;
  final WeeklyQuotaModel weeklyQuota;
  final List<TimeTrackingProjectModel> projects;
  final List<TimeTrackingProjectModel> allProjects;
  final List<TimeTrackingShiftModel> recentLogs;
  final List<ActiveStaffLogModel> activeStaff;
  final List<StaffTimeSettingModel> staffSettings;
  final int submittedEodCount;

  TimeTrackingStatusModel({
    required this.serverEpoch,
    required this.localSyncEpoch,
    required this.isSuperAdmin,
    this.activeLog,
    this.pendingEodLog,
    required this.weeklyQuota,
    required this.projects,
    required this.allProjects,
    required this.recentLogs,
    required this.activeStaff,
    required this.staffSettings,
    this.submittedEodCount = 0,
  });

  /// Offset between server Unix epoch and local device Unix epoch.
  /// Guarantees 100% drift-free, timezone-independent elapsed timing.
  int get clockOffsetSeconds => serverEpoch - localSyncEpoch;

  int get currentServerEpoch =>
      (DateTime.now().millisecondsSinceEpoch ~/ 1000) + clockOffsetSeconds;

  factory TimeTrackingStatusModel.fromJson(Map<String, dynamic> json) {
    final nowLocalEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return TimeTrackingStatusModel(
      serverEpoch: (json['server_epoch'] as num?)?.toInt() ?? nowLocalEpoch,
      localSyncEpoch: nowLocalEpoch,
      isSuperAdmin: json['is_super_admin'] == true,
      activeLog: json['active_log'] != null
          ? TimeTrackingShiftModel.fromJson(Map<String, dynamic>.from(json['active_log']))
          : null,
      pendingEodLog: json['pending_eod_log'] != null
          ? TimeTrackingShiftModel.fromJson(Map<String, dynamic>.from(json['pending_eod_log']))
          : null,
      weeklyQuota: WeeklyQuotaModel.fromJson(
        Map<String, dynamic>.from(json['weekly_quota'] ?? {}),
      ),
      projects: (json['projects'] as List? ?? [])
          .map((e) => TimeTrackingProjectModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      allProjects: (json['all_projects'] as List? ?? [])
          .map((e) => TimeTrackingProjectModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      recentLogs: (json['recent_logs'] as List? ?? [])
          .map((e) => TimeTrackingShiftModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      activeStaff: (json['active_staff'] as List? ?? [])
          .map((e) => ActiveStaffLogModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      staffSettings: (json['staff_settings'] as List? ?? [])
          .map((e) => StaffTimeSettingModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      submittedEodCount: (json['submitted_eod_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class TimeTrackingShiftModel {
  final int id;
  final int? projectId;
  final String projectName;
  final String projectColor;
  final String status; // 'working', 'on_break', 'clocked_out'
  final String? clockIn;
  final int? clockInEpoch;
  final String? clockOut;
  final int? clockOutEpoch;
  final int? breakStartEpoch;
  final int totalBreakMinutes;
  final int totalWorkMinutes;
  final int activeSeconds;
  final String shiftNote;
  final bool hasEodReport;
  final int? eodReportId;
  final bool isAutoClockedOut;

  TimeTrackingShiftModel({
    required this.id,
    this.projectId,
    required this.projectName,
    required this.projectColor,
    required this.status,
    this.clockIn,
    this.clockInEpoch,
    this.clockOut,
    this.clockOutEpoch,
    this.breakStartEpoch,
    required this.totalBreakMinutes,
    required this.totalWorkMinutes,
    required this.activeSeconds,
    required this.shiftNote,
    required this.hasEodReport,
    this.eodReportId,
    required this.isAutoClockedOut,
  });

  bool get isWorking => status.toLowerCase() == 'working';
  bool get isOnBreak => status.toLowerCase() == 'on_break';
  bool get isClockedOut => status.toLowerCase() == 'clocked_out';

  /// Compute drift-free live active work seconds using server-adjusted epoch.
  int computeLiveWorkSeconds(int serverNowEpoch) {
    if (isClockedOut || clockInEpoch == null) {
      return totalWorkMinutes * 60;
    }
    final elapsedTotal = (serverNowEpoch - clockInEpoch!).clamp(0, 86400 * 14);
    int breakSecs = totalBreakMinutes * 60;
    if (isOnBreak && breakStartEpoch != null) {
      breakSecs += (serverNowEpoch - breakStartEpoch!).clamp(0, 86400 * 7);
    }
    return (elapsedTotal - breakSecs).clamp(0, 86400 * 14);
  }

  /// Compute live current break duration in seconds when on break.
  int computeLiveBreakSeconds(int serverNowEpoch) {
    int breakSecs = totalBreakMinutes * 60;
    if (isOnBreak && breakStartEpoch != null) {
      breakSecs += (serverNowEpoch - breakStartEpoch!).clamp(0, 86400 * 7);
    }
    return breakSecs;
  }

  factory TimeTrackingShiftModel.fromJson(Map<String, dynamic> json) {
    return TimeTrackingShiftModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project_id'] as num?)?.toInt(),
      projectName: (json['project_name'] ?? 'General').toString(),
      projectColor: (json['project_color'] ?? '#00dbe9').toString(),
      status: (json['status'] ?? 'clocked_out').toString(),
      clockIn: json['clock_in']?.toString(),
      clockInEpoch: (json['clock_in_epoch'] as num?)?.toInt(),
      clockOut: json['clock_out']?.toString(),
      clockOutEpoch: (json['clock_out_epoch'] as num?)?.toInt(),
      breakStartEpoch: (json['break_start_epoch'] as num?)?.toInt(),
      totalBreakMinutes: (json['total_break_minutes'] as num?)?.toInt() ?? 0,
      totalWorkMinutes: (json['total_work_minutes'] as num?)?.toInt() ?? 0,
      activeSeconds: (json['active_seconds'] as num?)?.toInt() ?? 0,
      shiftNote: (json['shift_note'] ?? '').toString(),
      hasEodReport: json['has_eod_report'] == true,
      eodReportId: (json['eod_report_id'] as num?)?.toInt(),
      isAutoClockedOut: json['is_auto_clocked_out'] == true,
    );
  }
}

class WeeklyQuotaModel {
  final int limitHours;
  final int limitMinutes;
  final int workedMinutes;
  final int remainingMinutes;
  final double percentUsed;
  final bool allowOvertime;
  final String quotaStatus; // 'normal', 'warning_30', 'warning_5', 'quota_reached'
  final bool autoClockedOut;

  WeeklyQuotaModel({
    required this.limitHours,
    required this.limitMinutes,
    required this.workedMinutes,
    required this.remainingMinutes,
    required this.percentUsed,
    required this.allowOvertime,
    required this.quotaStatus,
    required this.autoClockedOut,
  });

  factory WeeklyQuotaModel.fromJson(Map<String, dynamic> json) {
    return WeeklyQuotaModel(
      limitHours: (json['limit_hours'] as num?)?.toInt() ?? 40,
      limitMinutes: (json['limit_minutes'] as num?)?.toInt() ?? 2400,
      workedMinutes: (json['worked_minutes'] as num?)?.toInt() ?? 0,
      remainingMinutes: (json['remaining_minutes'] as num?)?.toInt() ?? 2400,
      percentUsed: (json['percent_used'] as num?)?.toDouble() ?? 0.0,
      allowOvertime: json['allow_overtime'] == true,
      quotaStatus: (json['quota_status'] ?? 'normal').toString(),
      autoClockedOut: json['auto_clocked_out'] == true,
    );
  }
}

class TimeTrackingProjectModel {
  final int id;
  final String name;
  final String color;
  final bool isActive;
  final int logsCount;

  TimeTrackingProjectModel({
    required this.id,
    required this.name,
    required this.color,
    this.isActive = true,
    this.logsCount = 0,
  });

  factory TimeTrackingProjectModel.fromJson(Map<String, dynamic> json) {
    return TimeTrackingProjectModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? 'General').toString(),
      color: (json['color'] ?? '#00dbe9').toString(),
      isActive: json['is_active'] != false,
      logsCount: (json['logs_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Parse hex color string (#RRGGBB or RRGGBB) cleanly with Electric Cyan fallback.
  static Color parseColor(String? hex) {
    if (hex == null || hex.trim().isEmpty) return const Color(0xFF00DBE9);
    try {
      final clean = hex.trim().replaceAll('#', '');
      if (clean.length == 6) {
        return Color(int.parse('FF$clean', radix: 16));
      }
      if (clean.length == 8) {
        return Color(int.parse(clean, radix: 16));
      }
    } catch (_) {}
    return const Color(0xFF00DBE9);
  }
}

class ActiveStaffLogModel {
  final int id;
  final int userId;
  final String userName;
  final String userEmail;
  final String userRole;
  final String projectName;
  final String projectColor;
  final String status;
  final int? clockInEpoch;
  final int? breakStartEpoch;
  final int totalBreakMinutes;
  final int activeSeconds;
  final String shiftNote;

  ActiveStaffLogModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.userRole,
    required this.projectName,
    required this.projectColor,
    required this.status,
    this.clockInEpoch,
    this.breakStartEpoch,
    required this.totalBreakMinutes,
    required this.activeSeconds,
    required this.shiftNote,
  });

  bool get isWorking => status.toLowerCase() == 'working';
  bool get isOnBreak => status.toLowerCase() == 'on_break';

  int computeLiveWorkSeconds(int serverNowEpoch) {
    if (clockInEpoch == null) return activeSeconds;
    final elapsedTotal = (serverNowEpoch - clockInEpoch!).clamp(0, 86400 * 14);
    int breakSecs = totalBreakMinutes * 60;
    if (isOnBreak && breakStartEpoch != null) {
      breakSecs += (serverNowEpoch - breakStartEpoch!).clamp(0, 86400 * 7);
    }
    return (elapsedTotal - breakSecs).clamp(0, 86400 * 14);
  }

  factory ActiveStaffLogModel.fromJson(Map<String, dynamic> json) {
    return ActiveStaffLogModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      userName: (json['user_name'] ?? 'Staff').toString(),
      userEmail: (json['user_email'] ?? '').toString(),
      userRole: (json['user_role'] ?? 'admin').toString(),
      projectName: (json['project_name'] ?? 'General').toString(),
      projectColor: (json['project_color'] ?? '#00dbe9').toString(),
      status: (json['status'] ?? 'working').toString(),
      clockInEpoch: (json['clock_in_epoch'] as num?)?.toInt(),
      breakStartEpoch: (json['break_start_epoch'] as num?)?.toInt(),
      totalBreakMinutes: (json['total_break_minutes'] as num?)?.toInt() ?? 0,
      activeSeconds: (json['active_seconds'] as num?)?.toInt() ?? 0,
      shiftNote: (json['shift_note'] ?? '').toString(),
    );
  }
}

class StaffTimeSettingModel {
  final int id;
  final String name;
  final String email;
  final String role;
  final int weeklyHoursLimit;
  final bool allowOvertime;
  final int shiftReminderHours;
  final int maxShiftHours;
  final int workedMinutes;
  final int remainingMinutes;
  final List<int> assignedProjectIds;
  final bool isClockedIn;
  final String activeStatus;

  StaffTimeSettingModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.weeklyHoursLimit,
    required this.allowOvertime,
    required this.shiftReminderHours,
    required this.maxShiftHours,
    required this.workedMinutes,
    required this.remainingMinutes,
    required this.assignedProjectIds,
    required this.isClockedIn,
    required this.activeStatus,
  });

  bool get isSuperAdmin => role.toLowerCase() == 'super_admin';

  factory StaffTimeSettingModel.fromJson(Map<String, dynamic> json) {
    return StaffTimeSettingModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'admin').toString(),
      weeklyHoursLimit: (json['weekly_hours_limit'] as num?)?.toInt() ?? 40,
      allowOvertime: json['allow_overtime'] == true,
      shiftReminderHours: (json['shift_reminder_hours'] as num?)?.toInt() ?? 8,
      maxShiftHours: (json['max_shift_hours'] as num?)?.toInt() ?? 12,
      workedMinutes: (json['worked_minutes'] as num?)?.toInt() ?? 0,
      remainingMinutes: (json['remaining_minutes'] as num?)?.toInt() ?? 2400,
      assignedProjectIds: (json['assigned_project_ids'] as List? ?? [])
          .map((e) => (e as num).toInt())
          .toList(),
      isClockedIn: json['is_clocked_in'] == true,
      activeStatus: (json['active_status'] ?? 'clocked_out').toString(),
    );
  }
}

class EodShiftSummaryModel {
  final int id;
  final int? projectId;
  final String projectName;
  final String projectColor;
  final String status;
  final String? clockInLabel;
  final String? clockOutLabel;
  final int totalWorkMinutes;
  final int totalBreakMinutes;
  final String shiftNote;
  final bool isAutoClockedOut;

  EodShiftSummaryModel({
    required this.id,
    this.projectId,
    required this.projectName,
    required this.projectColor,
    required this.status,
    this.clockInLabel,
    this.clockOutLabel,
    required this.totalWorkMinutes,
    required this.totalBreakMinutes,
    required this.shiftNote,
    required this.isAutoClockedOut,
  });

  factory EodShiftSummaryModel.fromJson(Map<String, dynamic> json) {
    return EodShiftSummaryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project_id'] as num?)?.toInt(),
      projectName: (json['project_name'] ?? 'General').toString(),
      projectColor: (json['project_color'] ?? '#00dbe9').toString(),
      status: (json['status'] ?? 'clocked_out').toString(),
      clockInLabel: json['clock_in_label']?.toString(),
      clockOutLabel: json['clock_out_label']?.toString(),
      totalWorkMinutes: (json['total_work_minutes'] as num?)?.toInt() ?? 0,
      totalBreakMinutes: (json['total_break_minutes'] as num?)?.toInt() ?? 0,
      shiftNote: (json['shift_note'] ?? '').toString(),
      isAutoClockedOut: json['is_auto_clocked_out'] == true,
    );
  }
}

class EodReportModel {
  final int id;
  final int userId;
  final String userName;
  final String userEmail;
  final String userRole;
  final int? timeTrackingLogId;
  final String? reportDate;
  final String? createdAt;
  final String submittedAtLabel;
  final String tasksCompleted;
  final String? tasksInProgress;
  final String? blockers;
  final String? tomorrowPlan;
  final String status; // 'submitted' | 'reviewed'
  final int? reviewedBy;
  final String? reviewerName;
  final String? reviewedAt;
  final List<String> attachmentUrls;
  final EodShiftSummaryModel? shift;

  EodReportModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.userRole,
    this.timeTrackingLogId,
    this.reportDate,
    this.createdAt,
    required this.submittedAtLabel,
    required this.tasksCompleted,
    this.tasksInProgress,
    this.blockers,
    this.tomorrowPlan,
    required this.status,
    this.reviewedBy,
    this.reviewerName,
    this.reviewedAt,
    required this.attachmentUrls,
    this.shift,
  });

  bool get isReviewed => status.toLowerCase() == 'reviewed';

  factory EodReportModel.fromJson(Map<String, dynamic> json) {
    return EodReportModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      userName: (json['user_name'] ?? 'Staff Member').toString(),
      userEmail: (json['user_email'] ?? '').toString(),
      userRole: (json['user_role'] ?? 'admin').toString(),
      timeTrackingLogId: (json['time_tracking_log_id'] as num?)?.toInt(),
      reportDate: json['report_date']?.toString(),
      createdAt: json['created_at']?.toString(),
      submittedAtLabel: (json['submitted_at_label'] ?? '').toString(),
      tasksCompleted: (json['tasks_completed'] ?? '').toString(),
      tasksInProgress: json['tasks_in_progress']?.toString(),
      blockers: json['blockers']?.toString(),
      tomorrowPlan: json['tomorrow_plan']?.toString(),
      status: (json['status'] ?? 'submitted').toString(),
      reviewedBy: (json['reviewed_by'] as num?)?.toInt(),
      reviewerName: json['reviewer_name']?.toString(),
      reviewedAt: json['reviewed_at']?.toString(),
      attachmentUrls: (json['attachment_urls'] as List? ?? [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      shift: json['shift'] != null
          ? EodShiftSummaryModel.fromJson(Map<String, dynamic>.from(json['shift']))
          : null,
    );
  }
}

class EodSubmitterModel {
  final int id;
  final String name;
  final String role;
  final int reportCount;

  EodSubmitterModel({
    required this.id,
    required this.name,
    required this.role,
    required this.reportCount,
  });

  factory EodSubmitterModel.fromJson(Map<String, dynamic> json) {
    return EodSubmitterModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      role: (json['role'] ?? 'admin').toString(),
      reportCount: (json['report_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class EodReportsPageModel {
  final bool isSuperAdmin;
  final List<EodReportModel> reports;
  final int currentPage;
  final int lastPage;
  final int total;
  final List<EodSubmitterModel> submitters;

  EodReportsPageModel({
    required this.isSuperAdmin,
    required this.reports,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.submitters,
  });

  factory EodReportsPageModel.fromJson(Map<String, dynamic> json) {
    final pagination = Map<String, dynamic>.from(json['pagination'] ?? {});
    return EodReportsPageModel(
      isSuperAdmin: json['is_super_admin'] == true,
      reports: (json['reports'] as List? ?? [])
          .map((e) => EodReportModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      currentPage: (pagination['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (pagination['last_page'] as num?)?.toInt() ?? 1,
      total: (pagination['total'] as num?)?.toInt() ?? 0,
      submitters: (json['submitters'] as List? ?? [])
          .map((e) => EodSubmitterModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class WeeklyDayHeaderModel {
  final String date;
  final String dayName;
  final String dayShort;
  final String dayNum;
  final String formatted;
  final bool isToday;

  WeeklyDayHeaderModel({
    required this.date,
    required this.dayName,
    required this.dayShort,
    required this.dayNum,
    required this.formatted,
    required this.isToday,
  });

  factory WeeklyDayHeaderModel.fromJson(Map<String, dynamic> json) {
    return WeeklyDayHeaderModel(
      date: (json['date'] ?? '').toString(),
      dayName: (json['day_name'] ?? '').toString(),
      dayShort: (json['day_short'] ?? '').toString(),
      dayNum: (json['day_num'] ?? '').toString(),
      formatted: (json['formatted'] ?? '').toString(),
      isToday: json['is_today'] == true,
    );
  }
}

class WeeklyLogDetailModel {
  final int id;
  final int? projectId;
  final String projectName;
  final String projectColor;
  final String status;
  final String clockInDate;
  final String clockInTime;
  final String clockOutDate;
  final String clockOutTime;
  final int breakMinutes;
  final String shiftNote;
  final String editReason;

  WeeklyLogDetailModel({
    required this.id,
    this.projectId,
    required this.projectName,
    required this.projectColor,
    required this.status,
    required this.clockInDate,
    required this.clockInTime,
    required this.clockOutDate,
    required this.clockOutTime,
    required this.breakMinutes,
    required this.shiftNote,
    required this.editReason,
  });

  factory WeeklyLogDetailModel.fromJson(Map<String, dynamic> json) {
    return WeeklyLogDetailModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project_id'] as num?)?.toInt(),
      projectName: (json['project_name'] ?? 'General').toString(),
      projectColor: (json['project_color'] ?? '#00dbe9').toString(),
      status: (json['status'] ?? 'clocked_out').toString(),
      clockInDate: (json['clock_in_date'] ?? '').toString(),
      clockInTime: (json['clock_in_time'] ?? '09:00').toString(),
      clockOutDate: (json['clock_out_date'] ?? '').toString(),
      clockOutTime: (json['clock_out_time'] ?? '17:00').toString(),
      breakMinutes: (json['break_minutes'] as num?)?.toInt() ?? 0,
      shiftNote: (json['shift_note'] ?? '').toString(),
      editReason: (json['edit_reason'] ?? '').toString(),
    );
  }
}

class WeeklyCellModel {
  final String date;
  final int minutes;
  final String formatted;
  final bool hasShift;
  final int shiftCount;
  final int? logId;
  final int? reportId;
  final bool isRunning;
  final bool isEdited;
  final WeeklyLogDetailModel? logDetail;

  WeeklyCellModel({
    required this.date,
    required this.minutes,
    required this.formatted,
    required this.hasShift,
    required this.shiftCount,
    this.logId,
    this.reportId,
    required this.isRunning,
    required this.isEdited,
    this.logDetail,
  });

  factory WeeklyCellModel.fromJson(Map<String, dynamic> json) {
    return WeeklyCellModel(
      date: (json['date'] ?? '').toString(),
      minutes: (json['minutes'] as num?)?.toInt() ?? 0,
      formatted: (json['formatted'] ?? '0m').toString(),
      hasShift: json['has_shift'] == true,
      shiftCount: (json['shift_count'] as num?)?.toInt() ?? 0,
      logId: (json['log_id'] as num?)?.toInt(),
      reportId: (json['report_id'] as num?)?.toInt(),
      isRunning: json['is_running'] == true,
      isEdited: json['is_edited'] == true,
      logDetail: json['log_detail'] != null
          ? WeeklyLogDetailModel.fromJson(Map<String, dynamic>.from(json['log_detail']))
          : null,
    );
  }
}

class WeeklyStaffRowModel {
  final int userId;
  final String userName;
  final String userEmail;
  final String userRole;
  final int totalMinutes;
  final String formattedTotal;
  final List<WeeklyCellModel> days;

  WeeklyStaffRowModel({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.userRole,
    required this.totalMinutes,
    required this.formattedTotal,
    required this.days,
  });

  factory WeeklyStaffRowModel.fromJson(Map<String, dynamic> json) {
    return WeeklyStaffRowModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      userName: (json['user_name'] ?? '').toString(),
      userEmail: (json['user_email'] ?? '').toString(),
      userRole: (json['user_role'] ?? 'admin').toString(),
      totalMinutes: (json['total_minutes'] as num?)?.toInt() ?? 0,
      formattedTotal: (json['formatted_total'] ?? '0m').toString(),
      days: (json['days'] as List? ?? [])
          .map((e) => WeeklyCellModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class WeeklyTimesheetModel {
  final String timezone;
  final String weekStart;
  final String weekEnd;
  final String prevWeekDate;
  final String nextWeekDate;
  final String periodLabel;
  final bool isCurrentWeek;
  final List<WeeklyDayHeaderModel> weekDays;
  final List<String> dayTotalsFormatted;
  final int grandTotalMinutes;
  final String grandTotalFormatted;
  final List<WeeklyStaffRowModel> rows;

  WeeklyTimesheetModel({
    required this.timezone,
    required this.weekStart,
    required this.weekEnd,
    required this.prevWeekDate,
    required this.nextWeekDate,
    required this.periodLabel,
    required this.isCurrentWeek,
    required this.weekDays,
    required this.dayTotalsFormatted,
    required this.grandTotalMinutes,
    required this.grandTotalFormatted,
    required this.rows,
  });

  factory WeeklyTimesheetModel.fromJson(Map<String, dynamic> json) {
    return WeeklyTimesheetModel(
      timezone: (json['timezone'] ?? 'Asia/Manila').toString(),
      weekStart: (json['week_start'] ?? '').toString(),
      weekEnd: (json['week_end'] ?? '').toString(),
      prevWeekDate: (json['prev_week_date'] ?? '').toString(),
      nextWeekDate: (json['next_week_date'] ?? '').toString(),
      periodLabel: (json['period_label'] ?? '').toString(),
      isCurrentWeek: json['is_current_week'] == true,
      weekDays: (json['week_days'] as List? ?? [])
          .map((e) => WeeklyDayHeaderModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      dayTotalsFormatted: (json['day_totals_formatted'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      grandTotalMinutes: (json['grand_total_minutes'] as num?)?.toInt() ?? 0,
      grandTotalFormatted: (json['grand_total_formatted'] ?? '0m').toString(),
      rows: (json['rows'] as List? ?? [])
          .map((e) => WeeklyStaffRowModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class MonthlyWeekSliceModel {
  final int index;
  final String label;
  final String dateRange;
  final String weekDate;
  final int minutes;
  final String formatted;
  final int shiftCount;

  MonthlyWeekSliceModel({
    required this.index,
    required this.label,
    required this.dateRange,
    required this.weekDate,
    required this.minutes,
    required this.formatted,
    required this.shiftCount,
  });

  factory MonthlyWeekSliceModel.fromJson(Map<String, dynamic> json) {
    return MonthlyWeekSliceModel(
      index: (json['index'] as num?)?.toInt() ?? 1,
      label: (json['label'] ?? 'W1').toString(),
      dateRange: (json['date_range'] ?? '').toString(),
      weekDate: (json['week_date'] ?? '').toString(),
      minutes: (json['minutes'] as num?)?.toInt() ?? 0,
      formatted: (json['formatted'] ?? '0m').toString(),
      shiftCount: (json['shift_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class MonthlyStaffRowModel {
  final int userId;
  final String userName;
  final String userEmail;
  final String userRole;
  final int totalMinutes;
  final String formattedTotal;
  final int allTimeMinutes;
  final String allTimeFormatted;
  final int daysWorked;
  final int eodsSubmitted;
  final String avgDailyHours;
  final List<MonthlyWeekSliceModel> weeks;

  MonthlyStaffRowModel({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.userRole,
    required this.totalMinutes,
    required this.formattedTotal,
    required this.allTimeMinutes,
    required this.allTimeFormatted,
    required this.daysWorked,
    required this.eodsSubmitted,
    required this.avgDailyHours,
    required this.weeks,
  });

  factory MonthlyStaffRowModel.fromJson(Map<String, dynamic> json) {
    return MonthlyStaffRowModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      userName: (json['user_name'] ?? '').toString(),
      userEmail: (json['user_email'] ?? '').toString(),
      userRole: (json['user_role'] ?? 'admin').toString(),
      totalMinutes: (json['total_minutes'] as num?)?.toInt() ?? 0,
      formattedTotal: (json['formatted_total'] ?? '0m').toString(),
      allTimeMinutes: (json['all_time_minutes'] as num?)?.toInt() ?? 0,
      allTimeFormatted: (json['all_time_formatted'] ?? '0m').toString(),
      daysWorked: (json['days_worked'] as num?)?.toInt() ?? 0,
      eodsSubmitted: (json['eods_submitted'] as num?)?.toInt() ?? 0,
      avgDailyHours: (json['avg_daily_hours'] ?? '0h').toString(),
      weeks: (json['weeks'] as List? ?? [])
          .map((e) => MonthlyWeekSliceModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class MonthlyTimesheetModel {
  final String monthDate;
  final String monthLabel;
  final String prevMonthDate;
  final String nextMonthDate;
  final bool isCurrentMonth;
  final int grandTotalMinutes;
  final String grandTotalFormatted;
  final int allTimeGrandMinutes;
  final String allTimeGrandFormatted;
  final int totalDaysWorked;
  final int totalEodsCount;
  final List<MonthlyStaffRowModel> rows;

  MonthlyTimesheetModel({
    required this.monthDate,
    required this.monthLabel,
    required this.prevMonthDate,
    required this.nextMonthDate,
    required this.isCurrentMonth,
    required this.grandTotalMinutes,
    required this.grandTotalFormatted,
    required this.allTimeGrandMinutes,
    required this.allTimeGrandFormatted,
    required this.totalDaysWorked,
    required this.totalEodsCount,
    required this.rows,
  });

  factory MonthlyTimesheetModel.fromJson(Map<String, dynamic> json) {
    return MonthlyTimesheetModel(
      monthDate: (json['month_date'] ?? '').toString(),
      monthLabel: (json['month_label'] ?? '').toString(),
      prevMonthDate: (json['prev_month_date'] ?? '').toString(),
      nextMonthDate: (json['next_month_date'] ?? '').toString(),
      isCurrentMonth: json['is_current_month'] == true,
      grandTotalMinutes: (json['grand_total_minutes'] as num?)?.toInt() ?? 0,
      grandTotalFormatted: (json['grand_total_formatted'] ?? '0m').toString(),
      allTimeGrandMinutes: (json['all_time_grand_minutes'] as num?)?.toInt() ?? 0,
      allTimeGrandFormatted: (json['all_time_grand_formatted'] ?? '0m').toString(),
      totalDaysWorked: (json['total_days_worked'] as num?)?.toInt() ?? 0,
      totalEodsCount: (json['total_eods_count'] as num?)?.toInt() ?? 0,
      rows: (json['rows'] as List? ?? [])
          .map((e) => MonthlyStaffRowModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

