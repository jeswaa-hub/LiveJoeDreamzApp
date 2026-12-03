import 'dart:async';
import 'package:flutter/material.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/time_tracking_model.dart';
import 'package:dream_community_app/features/admin/services/time_tracking_service.dart';
import 'package:dream_community_app/features/admin/widgets/eod_report_detail_modal.dart';
import 'package:dream_community_app/features/admin/widgets/eod_report_modal.dart';
import 'package:dream_community_app/features/admin/widgets/manage_projects_modal.dart';
import 'package:dream_community_app/features/admin/widgets/manual_edit_time_modal.dart';
import 'package:dream_community_app/features/admin/widgets/staff_quota_modal.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class TimeTrackerWorkspaceView extends StatefulWidget {
  final VoidCallback? onTrackerChanged;

  const TimeTrackerWorkspaceView({super.key, this.onTrackerChanged});

  @override
  State<TimeTrackerWorkspaceView> createState() => TimeTrackerWorkspaceViewState();
}

class TimeTrackerWorkspaceViewState extends State<TimeTrackerWorkspaceView> {
  final TimeTrackingService _service = TimeTrackingService();
  final TextEditingController _shiftNoteController = TextEditingController();
  final TextEditingController _eodSearchController = TextEditingController();

  TimeTrackingStatusModel? _status;
  bool _isLoading = true;
  bool _isMutating = false;
  int? _selectedProjectId;
  int _subTabIndex = 0; // 0 = Team Status / Limits, 1 = EOD Reports, 2 = My Shifts, 3 = Weekly (SA)
  Timer? _secondTicker;

  EodReportsPageModel? _eodPage;
  bool _isLoadingEod = false;
  int? _eodFilterUserId;
  String _eodDateView = 'all'; // 'all' | 'daily' | 'weekly' | 'monthly'

  WeeklyTimesheetModel? _weeklyTimesheet;
  bool _isLoadingWeekly = false;
  String? _weeklySelectedDate;

  String _timesheetMode = 'weekly'; // 'weekly' | 'monthly'
  MonthlyTimesheetModel? _monthlyTimesheet;
  bool _isLoadingMonthly = false;
  String? _monthlySelectedDate;

  int _staffQuotaPage = 1;
  static const int _staffQuotaPerPage = 10;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _secondTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _status != null) {
        final hasActiveShift = _status!.activeLog != null || _status!.activeStaff.isNotEmpty;
        if (hasActiveShift) {
          setState(() {});
        }
      }
    });
  }

  @override
  void dispose() {
    _secondTicker?.cancel();
    _shiftNoteController.dispose();
    _eodSearchController.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    await _loadStatus();
    if (_subTabIndex == 1 || _eodPage != null) {
      await _loadEodReports();
    }
    if (_subTabIndex == 3 || _weeklyTimesheet != null) {
      await _loadWeeklyTimesheet(weekDate: _weeklySelectedDate);
    }
    if (_subTabIndex == 3 && _timesheetMode == 'monthly') {
      await _loadMonthlyTimesheet(monthDate: _monthlySelectedDate);
    }
  }

  Future<void> _loadMonthlyTimesheet({String? monthDate, bool showSpinner = false}) async {
    if (_status?.isSuperAdmin != true) return;
    if (showSpinner) {
      setState(() => _isLoadingMonthly = true);
    }
    _monthlySelectedDate = monthDate;
    final sheet = await _service.getMonthlyTimesheet(monthDate: monthDate);
    if (!mounted) return;
    setState(() {
      _isLoadingMonthly = false;
      if (sheet != null) {
        _monthlyTimesheet = sheet;
      }
    });
  }

  Future<void> _loadWeeklyTimesheet({String? weekDate, bool showSpinner = false}) async {
    if (_status?.isSuperAdmin != true) return;
    if (showSpinner) {
      setState(() => _isLoadingWeekly = true);
    }
    _weeklySelectedDate = weekDate;
    final sheet = await _service.getWeeklyTimesheet(weekDate: weekDate);
    if (!mounted) return;
    setState(() {
      _isLoadingWeekly = false;
      if (sheet != null) {
        _weeklyTimesheet = sheet;
      }
    });
  }

  Future<void> _loadEodReports({bool showSpinner = false}) async {
    if (showSpinner) {
      setState(() => _isLoadingEod = true);
    }
    final page = await _service.getEodReports(
      userId: _eodFilterUserId,
      dateView: _eodDateView,
      search: _eodSearchController.text,
    );
    if (!mounted) return;
    setState(() {
      _isLoadingEod = false;
      if (page != null) {
        _eodPage = page;
      }
    });
  }

  Future<void> _loadStatus({bool notifyParent = false}) async {
    final data = await _service.getStatus();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (data != null) {
        _status = data;
        if (data.activeLog != null) {
          _selectedProjectId = data.activeLog!.projectId;
          if (_shiftNoteController.text.isEmpty && data.activeLog!.shiftNote.isNotEmpty) {
            _shiftNoteController.text = data.activeLog!.shiftNote;
          }
        } else if (data.projects.isNotEmpty) {
          final stillValid = data.projects.any((p) => p.id == _selectedProjectId);
          if (_selectedProjectId == null || !stillValid) {
            _selectedProjectId = data.projects.first.id;
          }
        } else {
          _selectedProjectId = null;
        }
      }
    });

    if (notifyParent) {
      widget.onTrackerChanged?.call();
    }
    if (_subTabIndex == 1) {
      _loadEodReports();
    } else if (_subTabIndex == 3) {
      _loadWeeklyTimesheet(weekDate: _weeklySelectedDate);
      if (_timesheetMode == 'monthly') {
        _loadMonthlyTimesheet(monthDate: _monthlySelectedDate);
      }
    }
  }

  Future<void> _clockIn() async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    final res = await _service.clockIn(
      projectId: _selectedProjectId,
      shiftNote: _shiftNoteController.text,
    );
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Clocked in!', type: ToastType.success);
      await _loadStatus(notifyParent: true);
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to clock in.', type: ToastType.error);
    }
  }

  Future<void> _startBreak() async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    final res = await _service.startBreak();
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Break started.', type: ToastType.info);
      await _loadStatus(notifyParent: true);
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to start break.', type: ToastType.error);
    }
  }

  Future<void> _resumeWork() async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    final res = await _service.resumeWork();
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Work resumed!', type: ToastType.success);
      await _loadStatus(notifyParent: true);
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to resume work.', type: ToastType.error);
    }
  }

  Future<void> _saveShiftNote() async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    final res = await _service.updateShiftNote(_shiftNoteController.text);
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(context, 'Task focus note saved.', type: ToastType.success);
      await _loadStatus();
    } else {
      AppToast.show(context, res['message'] ?? 'Could not save note.', type: ToastType.error);
    }
  }

  void _openManageProjectsModal() {
    ManageProjectsModal.show(
      context,
      onChanged: () {
        _loadStatus(notifyParent: true);
        if (_weeklyTimesheet != null) {
          _loadWeeklyTimesheet(weekDate: _weeklySelectedDate);
        }
      },
    );
  }

  String _formatHms(int totalSeconds) {
    final s = totalSeconds.clamp(0, 86400 * 14);
    final hrs = s ~/ 3600;
    final mins = (s % 3600) ~/ 60;
    final secs = s % 60;
    return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatShortDuration(int totalSeconds) {
    final s = totalSeconds.clamp(0, 86400 * 14);
    final hrs = s ~/ 3600;
    final mins = (s % 3600) ~/ 60;
    if (hrs > 0) return '${hrs}h ${mins}m';
    return '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SafeArea(
        child: Center(
          child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.5),
        ),
      );
    }

    final status = _status;
    if (status == null) {
      return SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, color: Colors.white38, size: 42),
              const SizedBox(height: 10),
              Text('Could not load Time Tracker.', style: AppColors.geistMedium(13).copyWith(color: Colors.white70)),
              const SizedBox(height: 14),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: const Color(0xFF040A12)),
                onPressed: _loadStatus,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final activeLog = status.activeLog;
    final pendingEod = status.pendingEodLog;
    final serverNow = status.currentServerEpoch;
    final isWorking = activeLog?.isWorking ?? false;
    final isOnBreak = activeLog?.isOnBreak ?? false;
    final liveSeconds = activeLog?.computeLiveWorkSeconds(serverNow) ?? 0;

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.cyan,
        backgroundColor: const Color(0xFF0A1929),
        onRefresh: () => _loadStatus(notifyParent: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 105),
          children: [
            // 1. Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.access_time_filled_rounded, color: AppColors.cyan, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'TIME TRACKER',
                    style: AppColors.soraBold(16).copyWith(letterSpacing: 0.8, color: Colors.white),
                  ),
                ),
                if (status.isSuperAdmin)
                  GestureDetector(
                    onTap: _openManageProjectsModal,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A1929),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.folder_copy_outlined, size: 14, color: AppColors.cyan),
                          const SizedBox(width: 5),
                          Text('Projects', style: AppColors.geistBold(11).copyWith(color: AppColors.cyan)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // 2. Pending Auto-Clockout EOD Banner (if any)
            if (pendingEod != null)
              GestureDetector(
                onTap: () => EodReportModal.show(
                  context,
                  isPendingAutoClockout: true,
                  initialShiftNote: pendingEod.shiftNote,
                  onSubmitted: () {
                    _shiftNoteController.clear();
                    _loadStatus(notifyParent: true);
                  },
                ),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B), size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pending EOD Report Required',
                              style: AppColors.soraBold(13).copyWith(color: const Color(0xFFF59E0B)),
                            ),
                            Text(
                              'Tap to submit your accomplishments for auto-stopped shift',
                              style: AppColors.geistRegular(11).copyWith(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFF59E0B), size: 14),
                    ],
                  ),
                ),
              ),

            // 3. Weekly Quota Progress Card
            _buildWeeklyQuotaCard(status.weeklyQuota),
            const SizedBox(height: 14),

            // 4. Live Stopwatch & Punch Card
            _buildStopwatchCard(
              status: status,
              activeLog: activeLog,
              isWorking: isWorking,
              isOnBreak: isOnBreak,
              liveSeconds: liveSeconds,
              serverNow: serverNow,
            ),
            const SizedBox(height: 20),

            // 5. Sub-tabs: Team / Weekly (SA Only) / EOD Reports / My Shifts
            Row(
              children: [
                _buildSubTabChip(
                  index: 0,
                  label: status.isSuperAdmin
                      ? 'Team (${status.staffSettings.length})'
                      : 'On Duty (${status.activeStaff.length})',
                ),
                if (status.isSuperAdmin) ...[
                  const SizedBox(width: 5),
                  _buildSubTabChip(
                    index: 3,
                    label: 'Hours',
                  ),
                ],
                const SizedBox(width: 5),
                _buildSubTabChip(
                  index: 1,
                  label: status.isSuperAdmin
                      ? 'EODs (${_eodPage?.total ?? status.submittedEodCount})'
                      : 'My EODs (${_eodPage?.total ?? status.submittedEodCount})',
                ),
                const SizedBox(width: 5),
                _buildSubTabChip(
                  index: 2,
                  label: 'Shifts (${status.recentLogs.length})',
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_subTabIndex == 0)
              _buildTeamAndQuotasSection(status, serverNow)
            else if (_subTabIndex == 3 && status.isSuperAdmin)
              _buildWeeklyTimesheetSection(status)
            else if (_subTabIndex == 1)
              _buildEodReportsSection(status)
            else
              _buildRecentShiftsSection(status.recentLogs, status.isSuperAdmin),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyQuotaCard(WeeklyQuotaModel q) {
    final workedH = (q.workedMinutes / 60).toStringAsFixed(1);
    final remH = (q.remainingMinutes / 60).toStringAsFixed(1);
    final isWarning5 = q.quotaStatus == 'warning_5' || q.quotaStatus == 'quota_reached';
    final isWarning30 = q.quotaStatus == 'warning_30';

    Color barColor = AppColors.cyan;
    if (isWarning5 && !q.allowOvertime) {
      barColor = const Color(0xFFEF4444);
    } else if (isWarning30) {
      barColor = const Color(0xFFF59E0B);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1929),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: barColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'WEEKLY QUOTA (${workedH}h / ${q.limitHours}h)',
                style: AppColors.geistBold(10).copyWith(color: barColor, letterSpacing: 1.0),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: (q.allowOvertime ? const Color(0xFF22C55E) : barColor).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  q.allowOvertime ? 'OVERTIME ALLOWED' : '${remH}h LEFT',
                  style: AppColors.geistBold(9).copyWith(
                    color: q.allowOvertime ? const Color(0xFF22C55E) : barColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (q.percentUsed / 100).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: const Color(0xFF040A12),
              color: barColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStopwatchCard({
    required TimeTrackingStatusModel status,
    required TimeTrackingShiftModel? activeLog,
    required bool isWorking,
    required bool isOnBreak,
    required int liveSeconds,
    required int serverNow,
  }) {
    Color badgeColor = Colors.white70;
    String badgeText = 'OFF THE CLOCK';
    if (isWorking) {
      badgeColor = const Color(0xFF22C55E);
      badgeText = 'WORKING LIVE';
    } else if (isOnBreak) {
      badgeColor = const Color(0xFFF59E0B);
      badgeText = 'ON BREAK';
    }

    final activeProjectColor = activeLog != null
        ? TimeTrackingProjectModel.parseColor(activeLog.projectColor)
        : (_selectedProjectId != null
            ? TimeTrackingProjectModel.parseColor(
                status.projects.where((p) => p.id == _selectedProjectId).firstOrNull?.color,
              )
            : AppColors.cyan);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D172A), Color(0xFF070D18)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: activeProjectColor.withValues(alpha: activeLog != null ? 0.48 : 0.3),
          width: 1.3,
        ),
      ),
      child: Column(
        children: [
          // Status Badge + Active Project
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (activeLog != null) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: badgeColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      badgeText,
                      style: AppColors.geistBold(10).copyWith(color: badgeColor, letterSpacing: 1.2),
                    ),
                  ],
                ),
              ),
              if (activeLog != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: activeProjectColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: activeProjectColor.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: activeProjectColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            activeLog.projectName,
                            style: AppColors.geistBold(10).copyWith(color: activeProjectColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // Live HH:MM:SS Readout
          Text(
            _formatHms(liveSeconds),
            style: AppColors.soraBold(38).copyWith(letterSpacing: 2.5, color: Colors.white),
          ),

          if (isOnBreak && activeLog != null) ...[
            const SizedBox(height: 4),
            Text(
              'Break elapsed: ${_formatHms(activeLog.computeLiveBreakSeconds(serverNow))}',
              style: AppColors.geistMedium(11).copyWith(color: const Color(0xFFF59E0B)),
            ),
          ] else if (activeLog != null && activeLog.totalBreakMinutes > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Total break today: ${activeLog.totalBreakMinutes}m',
              style: AppColors.geistRegular(11).copyWith(color: Colors.white54),
            ),
          ],
          const SizedBox(height: 16),

          // Project Selector (when clocked out)
          if (activeLog == null && status.projects.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'PROJECT CATEGORY',
                style: AppColors.geistBold(10).copyWith(color: AppColors.cyan, letterSpacing: 1.0),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: status.projects.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final proj = status.projects[idx];
                  final selected = _selectedProjectId == proj.id;
                  final projColor = TimeTrackingProjectModel.parseColor(proj.color);
                  return GestureDetector(
                    onTap: () => setState(() => _selectedProjectId = proj.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? projColor.withValues(alpha: 0.18) : const Color(0xFF040A12),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? projColor : Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: projColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            proj.name,
                            style: AppColors.geistBold(11).copyWith(
                              color: selected ? Colors.white : Colors.white60,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Shift Task Focus Note
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF040A12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _shiftNoteController,
                    style: AppColors.geistRegular(12).copyWith(color: Colors.white),
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    decoration: InputDecoration(
                      hintText: activeLog != null ? 'Update current task focus note...' : 'Optional task focus note...',
                      hintStyle: AppColors.geistRegular(11).copyWith(color: Colors.white30),
                      prefixIcon: const Icon(Icons.edit_note_rounded, color: AppColors.cyan, size: 18),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                ),
                if (activeLog != null)
                  IconButton(
                    icon: const Icon(Icons.check_rounded, color: AppColors.cyan, size: 18),
                    tooltip: 'Save Note',
                    onPressed: _isMutating ? null : _saveShiftNote,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Action Buttons
          if (activeLog == null)
            GestureDetector(
              onTap: _isMutating ? null : _clockIn,
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: _isMutating ? AppColors.cyan.withValues(alpha: 0.5) : AppColors.cyan,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: _isMutating
                      ? []
                      : [
                          BoxShadow(
                            color: AppColors.cyan.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 3),
                          ),
                        ],
                ),
                child: Center(
                  child: _isMutating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF040A12)),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.play_arrow_rounded, color: Color(0xFF040A12), size: 22),
                            const SizedBox(width: 6),
                            Text(
                              'CLOCK IN NOW',
                              style: AppColors.soraBold(13).copyWith(
                                color: const Color(0xFF040A12),
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            )
          else
            Row(
              children: [
                // Break / Resume button
                Expanded(
                  child: GestureDetector(
                    onTap: _isMutating ? null : (isWorking ? _startBreak : _resumeWork),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: isWorking
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                            : AppColors.cyan,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isWorking ? const Color(0xFFF59E0B).withValues(alpha: 0.4) : AppColors.cyan,
                        ),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isWorking ? Icons.coffee_outlined : Icons.play_arrow_rounded,
                              size: 17,
                              color: isWorking ? const Color(0xFFF59E0B) : const Color(0xFF040A12),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isWorking ? 'Take Break' : 'Resume',
                              style: AppColors.soraBold(12).copyWith(
                                color: isWorking ? const Color(0xFFF59E0B) : const Color(0xFF040A12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Clock Out & Submit EOD button
                Expanded(
                  child: GestureDetector(
                    onTap: _isMutating
                        ? null
                        : () => EodReportModal.show(
                              context,
                              initialShiftNote: _shiftNoteController.text,
                              onSubmitted: () {
                                _shiftNoteController.clear();
                                _loadStatus(notifyParent: true);
                              },
                            ),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.45)),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.stop_circle_outlined, size: 17, color: Color(0xFFEF4444)),
                            const SizedBox(width: 6),
                            Text(
                              'Clock Out & EOD',
                              style: AppColors.soraBold(12).copyWith(color: const Color(0xFFEF4444)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSubTabChip({required int index, required String label}) {
    final active = _subTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _subTabIndex = index);
          if (index == 1 && _eodPage == null && !_isLoadingEod) {
            _loadEodReports(showSpinner: true);
          } else if (index == 3) {
            if (_timesheetMode == 'weekly' && _weeklyTimesheet == null && !_isLoadingWeekly) {
              _loadWeeklyTimesheet(showSpinner: true);
            } else if (_timesheetMode == 'monthly' && _monthlyTimesheet == null && !_isLoadingMonthly) {
              _loadMonthlyTimesheet(showSpinner: true);
            }
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? AppColors.cyan : const Color(0xFF0A1929),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? AppColors.cyan : Colors.white.withValues(alpha: 0.1)),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppColors.geistBold(11).copyWith(
              color: active ? const Color(0xFF040A12) : Colors.white70,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Future<void> _forceClockOutStaff(ActiveStaffLogModel staff) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0A1929),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Force Clock Out?', style: AppColors.soraBold(15).copyWith(color: Colors.white)),
        content: Text(
          'Stop ${staff.userName}\'s active timer on "${staff.projectName}" and record current time as clock-out?',
          style: AppColors.geistRegular(12).copyWith(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: AppColors.geistMedium(12).copyWith(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Force Stop'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    final res = await _service.forceClockOut(staff.id);
    if (!mounted) return;
    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Shift stopped.', type: ToastType.success);
      await _loadStatus(notifyParent: true);
    } else {
      AppToast.show(context, res['message'] ?? 'Could not stop shift.', type: ToastType.error);
    }
  }

  Future<void> _openShiftEodDetail(int eodReportId, bool isSuperAdmin) async {
    final report = await _service.getEodReportById(eodReportId);
    if (!mounted) return;
    if (report == null) {
      AppToast.show(context, 'Could not load EOD report details.', type: ToastType.error);
      return;
    }
    await EodReportDetailModal.show(
      context,
      reports: [report],
      isSuperAdmin: isSuperAdmin,
      onUpdated: () {
        _loadStatus(notifyParent: true);
        if (_eodPage != null) _loadEodReports();
      },
    );
  }

  Widget _buildTeamAndQuotasSection(TimeTrackingStatusModel status, int serverNow) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status.activeStaff.isNotEmpty) ...[
          Text(
            'CURRENTLY CLOCKED IN',
            style: AppColors.soraBold(11).copyWith(color: Colors.white60, letterSpacing: 1.0),
          ),
          const SizedBox(height: 8),
          ...status.activeStaff.map((staff) {
            final color = staff.isWorking ? const Color(0xFF22C55E) : const Color(0xFFF59E0B);
            final projColor = TimeTrackingProjectModel.parseColor(staff.projectColor);
            final live = _formatHms(staff.computeLiveWorkSeconds(serverNow));
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1929),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: projColor.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: color.withValues(alpha: 0.15),
                    child: Text(
                      staff.userName.isNotEmpty ? staff.userName[0].toUpperCase() : 'S',
                      style: AppColors.soraBold(12).copyWith(color: color),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(staff.userName, style: AppColors.soraBold(12).copyWith(color: Colors.white)),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: projColor, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '${staff.projectName}${staff.shiftNote.isNotEmpty ? " • ${staff.shiftNote}" : ""}',
                                style: AppColors.geistBold(10).copyWith(color: projColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(live, style: AppColors.soraBold(12).copyWith(color: color)),
                      Text(
                        staff.isWorking ? 'WORKING' : 'ON BREAK',
                        style: AppColors.geistBold(8).copyWith(color: color),
                      ),
                    ],
                  ),
                  if (status.isSuperAdmin) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _forceClockOutStaff(staff),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                        ),
                        child: const Icon(Icons.stop_rounded, color: Color(0xFFEF4444), size: 15),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
          const SizedBox(height: 12),
        ] else if (!status.isSuperAdmin) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, color: Colors.white.withValues(alpha: 0.4), size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'No team members are currently on the clock.',
                    style: AppColors.geistRegular(12).copyWith(color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Super Admin Staff Weekly Quotas List (Paginated: 10 per page)
        if (status.isSuperAdmin && status.staffSettings.isNotEmpty) ...() {
          final totalStaff = status.staffSettings.length;
          final totalPages = (totalStaff / _staffQuotaPerPage).ceil().clamp(1, 999);
          final safePage = _staffQuotaPage.clamp(1, totalPages);
          final startIdx = (safePage - 1) * _staffQuotaPerPage;
          final endIdx = (startIdx + _staffQuotaPerPage).clamp(0, totalStaff);
          final pageItems = status.staffSettings.sublist(startIdx, endIdx);

          return [
            Text(
              'STAFF WEEKLY QUOTAS (TAP TO CONFIGURE)',
              style: AppColors.soraBold(11).copyWith(color: const Color(0xFFF59E0B), letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            ...pageItems.map((staff) {
              final workedH = (staff.workedMinutes / 60).toStringAsFixed(1);
              final roleColor = staff.isSuperAdmin ? const Color(0xFFF59E0B) : AppColors.cyan;
              return GestureDetector(
                onTap: () => StaffQuotaModal.show(
                  context,
                  staff: staff,
                  allProjects: status.allProjects,
                  onSaved: () => _loadStatus(notifyParent: true),
                ),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1929),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: roleColor.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: roleColor.withValues(alpha: 0.14),
                        child: Text(
                          staff.name.isNotEmpty ? staff.name[0].toUpperCase() : 'A',
                          style: AppColors.soraBold(13).copyWith(color: roleColor),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    staff.name,
                                    style: AppColors.soraBold(12).copyWith(color: Colors.white),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (staff.isClockedIn) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '${workedH}h / ${staff.weeklyHoursLimit}h week • ${staff.allowOvertime ? "OT Allowed" : "Strict Cap"}',
                              style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.tune_rounded, color: Colors.white38, size: 18),
                    ],
                  ),
                ),
              );
            }),
            if (totalPages > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: safePage > 1 ? () => setState(() => _staffQuotaPage = safePage - 1) : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chevron_left_rounded,
                              size: 16,
                              color: safePage > 1 ? AppColors.cyan : Colors.white24,
                            ),
                            Text(
                              'Prev',
                              style: AppColors.geistBold(11).copyWith(
                                color: safePage > 1 ? AppColors.cyan : Colors.white24,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      'Page $safePage / $totalPages • $totalStaff staff',
                      style: AppColors.geistMedium(11).copyWith(color: Colors.white54),
                    ),
                    GestureDetector(
                      onTap: safePage < totalPages ? () => setState(() => _staffQuotaPage = safePage + 1) : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Next',
                              style: AppColors.geistBold(11).copyWith(
                                color: safePage < totalPages ? AppColors.cyan : Colors.white24,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: safePage < totalPages ? AppColors.cyan : Colors.white24,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ];
        }(),
      ],
    );
  }

  Widget _buildEodReportsSection(TimeTrackingStatusModel status) {
    final page = _eodPage;
    final reports = page?.reports ?? [];
    final submitters = page?.submitters ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search Box
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0A1929),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _eodSearchController,
                  style: AppColors.geistRegular(12).copyWith(color: Colors.white),
                  textInputAction: TextInputAction.search,
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                  onSubmitted: (_) => _loadEodReports(showSpinner: true),
                  decoration: InputDecoration(
                    hintText: status.isSuperAdmin
                        ? 'Search staff, tasks, blockers...'
                        : 'Search your EOD tasks...',
                    hintStyle: AppColors.geistRegular(11).copyWith(color: Colors.white30),
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.cyan, size: 18),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
              ),
              if (_eodSearchController.text.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 18),
                  onPressed: () {
                    _eodSearchController.clear();
                    _loadEodReports(showSpinner: true);
                  },
                )
              else
                IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.cyan, size: 18),
                  onPressed: () => _loadEodReports(showSpinner: true),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Date View Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final period in const [
                ('all', 'All Time'),
                ('daily', 'Today'),
                ('weekly', 'This Week'),
                ('monthly', 'This Month'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _eodDateView = period.$1);
                      _loadEodReports(showSpinner: true);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: _eodDateView == period.$1
                            ? AppColors.cyan.withValues(alpha: 0.16)
                            : const Color(0xFF0A1929),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _eodDateView == period.$1
                              ? AppColors.cyan
                              : Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Text(
                        period.$2,
                        style: AppColors.geistBold(10).copyWith(
                          color: _eodDateView == period.$1 ? AppColors.cyan : Colors.white60,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Super Admin Submitter Filter Chips
        if (status.isSuperAdmin && submitters.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() => _eodFilterUserId = null);
                    _loadEodReports(showSpinner: true);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _eodFilterUserId == null ? AppColors.cyan : const Color(0xFF0A1929),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _eodFilterUserId == null
                            ? AppColors.cyan
                            : Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Text(
                      'All Staff (${submitters.fold<int>(0, (sum, s) => sum + s.reportCount)})',
                      style: AppColors.geistBold(10).copyWith(
                        color: _eodFilterUserId == null ? const Color(0xFF040A12) : Colors.white70,
                      ),
                    ),
                  ),
                ),
                ...submitters.map((sub) {
                  final selected = _eodFilterUserId == sub.id;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _eodFilterUserId = sub.id);
                      _loadEodReports(showSpinner: true);
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.cyan : const Color(0xFF0A1929),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected ? AppColors.cyan : Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Text(
                        '${sub.name.split(' ').first} (${sub.reportCount})',
                        style: AppColors.geistBold(10).copyWith(
                          color: selected ? const Color(0xFF040A12) : Colors.white70,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),

        if (_isLoadingEod)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.2),
            ),
          )
        else if (reports.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Center(
              child: Text(
                'No EOD reports match this filter.',
                style: AppColors.geistRegular(12).copyWith(color: Colors.white54),
              ),
            ),
          )
        else
          ...reports.asMap().entries.map((entry) {
            final idx = entry.key;
            final r = entry.value;
            final shift = r.shift;
            final projColor = TimeTrackingProjectModel.parseColor(shift?.projectColor);
            final hasBlocker = r.blockers != null && r.blockers!.trim().isNotEmpty;
            final durText = shift != null ? _formatShortDuration(shift.totalWorkMinutes * 60) : null;

            return GestureDetector(
              onTap: () => EodReportDetailModal.show(
                context,
                reports: reports,
                initialIndex: idx,
                isSuperAdmin: status.isSuperAdmin,
                onUpdated: () {
                  _loadStatus(notifyParent: true);
                  _loadEodReports();
                },
              ),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1929),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: projColor.withValues(alpha: 0.28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: projColor.withValues(alpha: 0.16),
                          child: Text(
                            r.userName.isNotEmpty ? r.userName[0].toUpperCase() : 'S',
                            style: AppColors.soraBold(12).copyWith(color: projColor),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.userName,
                                style: AppColors.soraBold(12).copyWith(color: Colors.white),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                r.submittedAtLabel.isNotEmpty ? r.submittedAtLabel : (r.reportDate ?? ''),
                                style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: (r.isReviewed ? const Color(0xFF22C55E) : AppColors.cyan)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            r.isReviewed ? 'REVIEWED' : 'SUBMITTED',
                            style: AppColors.geistBold(8).copyWith(
                              color: r.isReviewed ? const Color(0xFF22C55E) : AppColors.cyan,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      r.tasksCompleted,
                      style: AppColors.geistRegular(12).copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: projColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            shift?.projectName ?? 'General',
                            style: AppColors.geistBold(10).copyWith(color: projColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (durText != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            '• $durText',
                            style: AppColors.geistBold(10).copyWith(color: Colors.white54),
                          ),
                        ],
                        const Spacer(),
                        if (hasBlocker)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'BLOCKER',
                              style: AppColors.geistBold(8).copyWith(color: const Color(0xFFEF4444)),
                            ),
                          ),
                        if (r.attachmentUrls.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.cyan.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.photo_library_outlined, color: AppColors.cyan, size: 11),
                                const SizedBox(width: 3),
                                Text(
                                  '${r.attachmentUrls.length}',
                                  style: AppColors.geistBold(9).copyWith(color: AppColors.cyan),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRecentShiftsSection(List<TimeTrackingShiftModel> logs, bool isSuperAdmin) {
    if (logs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF0A1929),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Center(
          child: Text('No shifts recorded yet.', style: AppColors.geistRegular(12).copyWith(color: Colors.white54)),
        ),
      );
    }

    return Column(
      children: logs.map((log) {
        final projColor = TimeTrackingProjectModel.parseColor(log.projectColor);
        final durText = _formatShortDuration(log.totalWorkMinutes * 60);
        final canOpenEod = log.hasEodReport && log.eodReportId != null;

        return GestureDetector(
          onTap: canOpenEod ? () => _openShiftEodDetail(log.eodReportId!, isSuperAdmin) : null,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: projColor.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: projColor, shape: BoxShape.circle)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(log.projectName, style: AppColors.soraBold(12).copyWith(color: projColor)),
                      Text(
                        log.clockIn != null ? log.clockIn!.split('T').first : 'Recent shift',
                        style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                      ),
                    ],
                  ),
                ),
                if (log.hasEodReport)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('VIEW EOD', style: AppColors.geistBold(9).copyWith(color: const Color(0xFF22C55E))),
                  ),
                Text(durText, style: AppColors.soraBold(13).copyWith(color: projColor)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildWeeklyTimesheetSection(TimeTrackingStatusModel status) {
    final sheet = _weeklyTimesheet;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Weekly / Monthly Toggle Strip (Super Admin Only)
        Row(
          children: [
            _buildModeToggleChip(
              label: 'Weekly Edit',
              active: _timesheetMode == 'weekly',
              onTap: () {
                setState(() => _timesheetMode = 'weekly');
                if (_weeklyTimesheet == null && !_isLoadingWeekly) {
                  _loadWeeklyTimesheet(showSpinner: true);
                }
              },
            ),
            const SizedBox(width: 8),
            _buildModeToggleChip(
              label: 'Monthly Totals',
              active: _timesheetMode == 'monthly',
              onTap: () {
                setState(() => _timesheetMode = 'monthly');
                if (_monthlyTimesheet == null && !_isLoadingMonthly) {
                  _loadMonthlyTimesheet(showSpinner: true);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (_timesheetMode == 'monthly')
          _buildMonthlyTimesheetView()
        else ...[
        // Week Period Navigator Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0A1929),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cyan.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: sheet == null || _isLoadingWeekly
                    ? null
                    : () => _loadWeeklyTimesheet(weekDate: sheet.prevWeekDate, showSpinner: true),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF040A12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: const Icon(Icons.chevron_left_rounded, color: Colors.white70, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      sheet?.periodLabel ?? 'Loading week...',
                      style: AppColors.soraBold(12).copyWith(color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (sheet != null)
                          Text(
                            'Team Total: ${sheet.grandTotalFormatted}',
                            style: AppColors.geistBold(10).copyWith(color: AppColors.cyan),
                          ),
                        if (sheet != null && !sheet.isCurrentWeek) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => _loadWeeklyTimesheet(weekDate: null, showSpinner: true),
                            child: Text(
                              'This Week',
                              style: AppColors.geistBold(10).copyWith(
                                color: const Color(0xFFF59E0B),
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: sheet == null || _isLoadingWeekly
                    ? null
                    : () => _loadWeeklyTimesheet(weekDate: sheet.nextWeekDate, showSpinner: true),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF040A12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'TAP ANY DAY TO EDIT OR ADD MANUAL SHIFT',
          style: AppColors.geistBold(9).copyWith(color: Colors.white54, letterSpacing: 0.9),
        ),
        const SizedBox(height: 10),

        if (_isLoadingWeekly)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 34),
            child: Center(child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.2)),
          )
        else if (sheet == null || sheet.rows.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Center(
              child: Text(
                'No weekly timesheet records found.',
                style: AppColors.geistRegular(12).copyWith(color: Colors.white54),
              ),
            ),
          )
        else
          ...sheet.rows.map((row) {
            final isSa = row.userRole.toLowerCase() == 'super_admin';
            final roleColor = isSa ? const Color(0xFFF59E0B) : AppColors.cyan;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1929),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: roleColor.withValues(alpha: 0.22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: roleColor.withValues(alpha: 0.14),
                        child: Text(
                          row.userName.isNotEmpty ? row.userName[0].toUpperCase() : 'S',
                          style: AppColors.soraBold(12).copyWith(color: roleColor),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.userName,
                              style: AppColors.soraBold(13).copyWith(color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              row.userEmail,
                              style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.cyan.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          row.formattedTotal,
                          style: AppColors.soraBold(11).copyWith(color: AppColors.cyan),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: List.generate(row.days.length, (i) {
                      final cell = row.days[i];
                      final header = i < sheet.weekDays.length ? sheet.weekDays[i] : null;
                      final isToday = header?.isToday ?? false;
                      final hasShift = cell.hasShift && cell.logDetail != null;
                      final projColor = hasShift
                          ? TimeTrackingProjectModel.parseColor(cell.logDetail!.projectColor)
                          : Colors.white24;

                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            if (hasShift) {
                              ManualEditTimeModal.showEdit(
                                context,
                                userName: row.userName,
                                date: cell.date,
                                projects: status.allProjects,
                                existingLog: cell.logDetail!,
                                onSaved: () {
                                  _loadStatus(notifyParent: true);
                                  _loadWeeklyTimesheet(weekDate: _weeklySelectedDate);
                                },
                                onViewEod: cell.reportId != null
                                    ? () => _openShiftEodDetail(cell.reportId!, status.isSuperAdmin)
                                    : null,
                              );
                            } else {
                              ManualEditTimeModal.showManual(
                                context,
                                userId: row.userId,
                                userName: row.userName,
                                date: cell.date,
                                projects: status.allProjects,
                                onSaved: () {
                                  _loadStatus(notifyParent: true);
                                  _loadWeeklyTimesheet(weekDate: _weeklySelectedDate);
                                },
                              );
                            }
                          },
                          child: Container(
                            margin: EdgeInsets.only(right: i < row.days.length - 1 ? 4 : 0),
                            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                            decoration: BoxDecoration(
                              color: hasShift
                                  ? projColor.withValues(alpha: 0.14)
                                  : const Color(0xFF040A12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isToday
                                    ? AppColors.cyan.withValues(alpha: 0.7)
                                    : hasShift
                                        ? projColor.withValues(alpha: 0.4)
                                        : Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  header?.dayShort ?? '',
                                  style: AppColors.geistBold(9).copyWith(
                                    color: isToday ? AppColors.cyan : Colors.white54,
                                  ),
                                ),
                                Text(
                                  header?.dayNum ?? '',
                                  style: AppColors.geistRegular(8).copyWith(
                                    color: isToday ? AppColors.cyan : Colors.white38,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                if (hasShift)
                                  Text(
                                    cell.minutes >= 60
                                        ? '${(cell.minutes / 60).toStringAsFixed(cell.minutes % 60 == 0 ? 0 : 1)}h'
                                        : '${cell.minutes}m',
                                    style: AppColors.soraBold(10).copyWith(color: projColor),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                else
                                  Icon(
                                    Icons.add_rounded,
                                    size: 13,
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                const SizedBox(height: 3),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (cell.isRunning)
                                      Container(
                                        width: 4,
                                        height: 4,
                                        margin: const EdgeInsets.symmetric(horizontal: 1),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF22C55E),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    if (cell.isEdited)
                                      Container(
                                        width: 4,
                                        height: 4,
                                        margin: const EdgeInsets.symmetric(horizontal: 1),
                                        decoration: const BoxDecoration(
                                          color: AppColors.cyan,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    if (!cell.isRunning && !cell.isEdited)
                                      const SizedBox(height: 4),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildModeToggleChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? AppColors.cyan.withValues(alpha: 0.16) : const Color(0xFF0A1929),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? AppColors.cyan : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppColors.geistBold(11).copyWith(
              color: active ? AppColors.cyan : Colors.white60,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthlyTimesheetView() {
    final sheet = _monthlyTimesheet;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Month Navigator Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0A1929),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cyan.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: sheet == null || _isLoadingMonthly
                    ? null
                    : () => _loadMonthlyTimesheet(monthDate: sheet.prevMonthDate, showSpinner: true),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF040A12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: const Icon(Icons.chevron_left_rounded, color: Colors.white70, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      sheet?.monthLabel ?? 'Loading month...',
                      style: AppColors.soraBold(13).copyWith(color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (sheet != null && !sheet.isCurrentMonth) ...[
                      const SizedBox(height: 2),
                      GestureDetector(
                        onTap: () => _loadMonthlyTimesheet(monthDate: null, showSpinner: true),
                        child: Text(
                          'Current Month',
                          style: AppColors.geistBold(10).copyWith(
                            color: const Color(0xFFF59E0B),
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: sheet == null || _isLoadingMonthly
                    ? null
                    : () => _loadMonthlyTimesheet(monthDate: sheet.nextMonthDate, showSpinner: true),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF040A12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_isLoadingMonthly)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 34),
            child: Center(child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.2)),
          )
        else if (sheet == null || sheet.rows.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Center(
              child: Text(
                'No monthly records found.',
                style: AppColors.geistRegular(12).copyWith(color: Colors.white54),
              ),
            ),
          )
        else ...[
          // Team Grand Totals Bento (Month Team Total + All-Time Team Total)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1929),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.cyan.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MONTH TEAM TOTAL',
                        style: AppColors.geistBold(9).copyWith(color: AppColors.cyan, letterSpacing: 0.8),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        sheet.grandTotalFormatted,
                        style: AppColors.soraBold(20).copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${sheet.totalDaysWorked} shift days • ${sheet.totalEodsCount} EODs',
                        style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1929),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ALL-TIME TEAM TOTAL',
                        style: AppColors.geistBold(9).copyWith(color: const Color(0xFFF59E0B), letterSpacing: 0.8),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        sheet.allTimeGrandFormatted,
                        style: AppColors.soraBold(20).copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${sheet.rows.length} staff combined',
                        style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Per-User Monthly Breakdown Cards
          ...sheet.rows.map((row) {
            final isSa = row.userRole.toLowerCase() == 'super_admin';
            final roleColor = isSa ? const Color(0xFFF59E0B) : AppColors.cyan;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1929),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: roleColor.withValues(alpha: 0.22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: roleColor.withValues(alpha: 0.14),
                        child: Text(
                          row.userName.isNotEmpty ? row.userName[0].toUpperCase() : 'S',
                          style: AppColors.soraBold(12).copyWith(color: roleColor),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.userName,
                              style: AppColors.soraBold(13).copyWith(color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${row.daysWorked}d worked • ${row.avgDailyHours} • All-time: ${row.allTimeFormatted}',
                              style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          row.formattedTotal,
                          style: AppColors.soraBold(12).copyWith(color: AppColors.cyan),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: List.generate(row.weeks.length, (i) {
                      final w = row.weeks[i];
                      final hasHrs = w.minutes > 0;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _timesheetMode = 'weekly');
                            _loadWeeklyTimesheet(weekDate: w.weekDate, showSpinner: true);
                          },
                          child: Container(
                            margin: EdgeInsets.only(right: i < row.weeks.length - 1 ? 5 : 0),
                            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                            decoration: BoxDecoration(
                              color: hasHrs
                                  ? AppColors.cyan.withValues(alpha: 0.12)
                                  : const Color(0xFF040A12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: hasHrs
                                    ? AppColors.cyan.withValues(alpha: 0.35)
                                    : Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  w.label,
                                  style: AppColors.geistBold(9).copyWith(
                                    color: hasHrs ? AppColors.cyan : Colors.white54,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  w.formatted,
                                  style: AppColors.soraBold(10).copyWith(
                                    color: hasHrs ? Colors.white : Colors.white30,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}
