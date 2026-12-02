import 'package:flutter/material.dart';
import 'package:dream_community_app/core/models/time_tracking_model.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/features/admin/services/time_tracking_service.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class ManualEditTimeModal extends StatefulWidget {
  final bool isEdit;
  final int userId;
  final String userName;
  final String date;
  final List<TimeTrackingProjectModel> projects;
  final WeeklyLogDetailModel? existingLog;
  final VoidCallback onSaved;
  final VoidCallback? onViewEod;

  const ManualEditTimeModal({
    super.key,
    required this.isEdit,
    required this.userId,
    required this.userName,
    required this.date,
    required this.projects,
    this.existingLog,
    required this.onSaved,
    this.onViewEod,
  });

  static Future<void> showManual(
    BuildContext context, {
    required int userId,
    required String userName,
    required String date,
    required List<TimeTrackingProjectModel> projects,
    required VoidCallback onSaved,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ManualEditTimeModal(
        isEdit: false,
        userId: userId,
        userName: userName,
        date: date,
        projects: projects,
        onSaved: onSaved,
      ),
    );
  }

  static Future<void> showEdit(
    BuildContext context, {
    required String userName,
    required String date,
    required List<TimeTrackingProjectModel> projects,
    required WeeklyLogDetailModel existingLog,
    required VoidCallback onSaved,
    VoidCallback? onViewEod,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ManualEditTimeModal(
        isEdit: true,
        userId: 0,
        userName: userName,
        date: date,
        projects: projects,
        existingLog: existingLog,
        onSaved: onSaved,
        onViewEod: onViewEod,
      ),
    );
  }

  @override
  State<ManualEditTimeModal> createState() => _ManualEditTimeModalState();
}

class _ManualEditTimeModalState extends State<ManualEditTimeModal> {
  final TimeTrackingService _service = TimeTrackingService();
  final TextEditingController _noteOrReasonCtrl = TextEditingController();
  final TextEditingController _tasksCtrl = TextEditingController();

  late String _clockInDate;
  late TimeOfDay _clockInTime;
  late String _clockOutDate;
  late TimeOfDay _clockOutTime;
  late int _breakMinutes;
  int? _selectedProjectId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.isEdit && widget.existingLog != null) {
      final log = widget.existingLog!;
      _clockInDate = log.clockInDate.isNotEmpty ? log.clockInDate : widget.date;
      _clockInTime = _parseTimeOfDay(log.clockInTime, const TimeOfDay(hour: 9, minute: 0));
      _clockOutDate = log.clockOutDate.isNotEmpty ? log.clockOutDate : _clockInDate;
      _clockOutTime = _parseTimeOfDay(log.clockOutTime, const TimeOfDay(hour: 17, minute: 0));
      _breakMinutes = log.breakMinutes;
      _selectedProjectId = log.projectId ?? widget.projects.firstOrNull?.id;
      _noteOrReasonCtrl.text = log.editReason;
    } else {
      _clockInDate = widget.date;
      _clockInTime = const TimeOfDay(hour: 9, minute: 0);
      _clockOutDate = widget.date;
      _clockOutTime = const TimeOfDay(hour: 17, minute: 0);
      _breakMinutes = 0;
      _selectedProjectId = widget.projects.firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _noteOrReasonCtrl.dispose();
    _tasksCtrl.dispose();
    super.dispose();
  }

  TimeOfDay _parseTimeOfDay(String hhmm, TimeOfDay fallback) {
    final parts = hhmm.split(':');
    if (parts.length >= 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
        return TimeOfDay(hour: h, minute: m);
      }
    }
    return fallback;
  }

  String _formatHhMm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _clockInTime : _clockOutTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.cyan,
            onPrimary: Color(0xFF040A12),
            surface: Color(0xFF0A1929),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _clockInTime = picked;
        } else {
          _clockOutTime = picked;
        }
      });
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final baseStr = isStart ? _clockInDate : _clockOutDate;
    final parsed = DateTime.tryParse(baseStr) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.cyan,
            onPrimary: Color(0xFF040A12),
            surface: Color(0xFF0A1929),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      final formatted =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      setState(() {
        if (isStart) {
          _clockInDate = formatted;
        } else {
          _clockOutDate = formatted;
        }
      });
    }
  }

  Future<void> _save() async {
    if (_selectedProjectId == null && !widget.isEdit) {
      AppToast.show(context, 'Please select a project category.', type: ToastType.error);
      return;
    }

    setState(() => _isSaving = true);
    Map<String, dynamic> res;

    if (widget.isEdit && widget.existingLog != null) {
      final clockInStr = '$_clockInDate ${_formatHhMm(_clockInTime)}';
      final clockOutStr = '$_clockOutDate ${_formatHhMm(_clockOutTime)}';
      res = await _service.updateTimeLog(
        logId: widget.existingLog!.id,
        clockIn: clockInStr,
        clockOut: clockOutStr,
        breakMinutes: _breakMinutes,
        projectId: _selectedProjectId,
        editReason: _noteOrReasonCtrl.text,
      );
    } else {
      res = await _service.storeManualTime(
        userId: widget.userId,
        date: _clockInDate,
        projectId: _selectedProjectId!,
        clockIn: _formatHhMm(_clockInTime),
        clockOut: _formatHhMm(_clockOutTime),
        breakMinutes: _breakMinutes,
        shiftNote: _noteOrReasonCtrl.text,
        tasksCompleted: _tasksCtrl.text,
      );
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Time saved.', type: ToastType.success);
      Navigator.pop(context);
      widget.onSaved();
    } else {
      AppToast.show(context, res['message'] ?? 'Could not save time.', type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxH = MediaQuery.of(context).size.height * 0.90;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: const BoxDecoration(
          color: Color(0xFF08121E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        widget.isEdit ? Icons.edit_calendar_rounded : Icons.more_time_rounded,
                        color: AppColors.cyan,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.isEdit ? 'EDIT SHIFT TIME' : 'ADD MANUAL SHIFT',
                            style: AppColors.soraBold(15).copyWith(color: Colors.white, letterSpacing: 0.5),
                          ),
                          Text(
                            '${widget.userName} • ${widget.date}',
                            style: AppColors.geistRegular(11).copyWith(color: Colors.white54),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (widget.onViewEod != null)
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          widget.onViewEod!();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            'EOD',
                            style: AppColors.geistBold(10).copyWith(color: const Color(0xFF22C55E)),
                          ),
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white60),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(color: Color(0x14FFFFFF), height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Clock In & Clock Out Pickers
                      Row(
                        children: [
                          Expanded(
                            child: _buildTimeBox(
                              label: 'CLOCK IN',
                              dateText: _clockInDate,
                              timeText: _clockInTime.format(context),
                              onTapTime: () => _pickTime(isStart: true),
                              onTapDate: widget.isEdit ? () => _pickDate(isStart: true) : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildTimeBox(
                              label: 'CLOCK OUT',
                              dateText: _clockOutDate,
                              timeText: _clockOutTime.format(context),
                              onTapTime: () => _pickTime(isStart: false),
                              onTapDate: widget.isEdit ? () => _pickDate(isStart: false) : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Break Minutes Stepper
                      Text(
                        'BREAK MINUTES',
                        style: AppColors.geistBold(10).copyWith(color: AppColors.cyan, letterSpacing: 1.0),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1929),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                        ),
                        child: Row(
                          children: [
                            _stepBtn(Icons.remove_rounded, () {
                              setState(() => _breakMinutes = (_breakMinutes - 5).clamp(0, 720));
                            }),
                            const SizedBox(width: 12),
                            Text('$_breakMinutes min', style: AppColors.soraBold(15).copyWith(color: Colors.white)),
                            const SizedBox(width: 12),
                            _stepBtn(Icons.add_rounded, () {
                              setState(() => _breakMinutes = (_breakMinutes + 5).clamp(0, 720));
                            }),
                            const Spacer(),
                            for (final m in [0, 30, 60])
                              Padding(
                                padding: const EdgeInsets.only(left: 5),
                                child: GestureDetector(
                                  onTap: () => setState(() => _breakMinutes = m),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _breakMinutes == m ? AppColors.cyan : const Color(0xFF040A12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${m}m',
                                      style: AppColors.geistBold(10).copyWith(
                                        color: _breakMinutes == m ? const Color(0xFF040A12) : Colors.white60,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Project Category Chips
                      if (widget.projects.isNotEmpty) ...[
                        Text(
                          'PROJECT CATEGORY',
                          style: AppColors.geistBold(10).copyWith(color: AppColors.cyan, letterSpacing: 1.0),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: widget.projects.map((p) {
                            final selected = _selectedProjectId == p.id;
                            final c = TimeTrackingProjectModel.parseColor(p.color);
                            return GestureDetector(
                              onTap: () => setState(() => _selectedProjectId = p.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                decoration: BoxDecoration(
                                  color: selected ? c.withValues(alpha: 0.16) : const Color(0xFF0A1929),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: selected ? c : Colors.white.withValues(alpha: 0.1),
                                    width: selected ? 1.4 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                                    const SizedBox(width: 6),
                                    Text(
                                      p.name,
                                      style: AppColors.geistBold(11).copyWith(color: selected ? c : Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Reason / Note
                      Text(
                        widget.isEdit ? 'AUDIT / EDIT REASON (OPTIONAL)' : 'SHIFT NOTE (OPTIONAL)',
                        style: AppColors.geistBold(10).copyWith(color: Colors.white60, letterSpacing: 1.0),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF040A12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                        ),
                        child: TextField(
                          controller: _noteOrReasonCtrl,
                          style: AppColors.geistRegular(12).copyWith(color: Colors.white),
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                          decoration: InputDecoration(
                            hintText: widget.isEdit
                                ? 'e.g. Forgot to clock out'
                                : 'e.g. Manual shift adjustment',
                            hintStyle: AppColors.geistRegular(11).copyWith(color: Colors.white30),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          ),
                        ),
                      ),

                      if (!widget.isEdit) ...[
                        const SizedBox(height: 14),
                        Text(
                          'TASKS COMPLETED (OPTIONAL — CREATES EOD)',
                          style: AppColors.geistBold(10).copyWith(color: Colors.white60, letterSpacing: 1.0),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF040A12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                          ),
                          child: TextField(
                            controller: _tasksCtrl,
                            maxLines: 3,
                            style: AppColors.geistRegular(12).copyWith(color: Colors.white),
                            onTapOutside: (_) => FocusScope.of(context).unfocus(),
                            decoration: InputDecoration(
                              hintText: 'Summarize completed tasks for EOD record...',
                              hintStyle: AppColors.geistRegular(11).copyWith(color: Colors.white30),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.all(12),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),

                      GestureDetector(
                        onTap: _isSaving ? null : _save,
                        child: Container(
                          width: double.infinity,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _isSaving ? AppColors.cyan.withValues(alpha: 0.5) : AppColors.cyan,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF040A12)),
                                )
                              : Text(
                                  widget.isEdit ? 'SAVE TIME ADJUSTMENT' : 'ADD MANUAL SHIFT',
                                  style: AppColors.soraBold(12).copyWith(
                                    color: const Color(0xFF040A12),
                                    letterSpacing: 0.9,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: const Color(0xFF040A12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
        ),
        child: Icon(icon, color: AppColors.cyan, size: 16),
      ),
    );
  }

  Widget _buildTimeBox({
    required String label,
    required String dateText,
    required String timeText,
    required VoidCallback onTapTime,
    VoidCallback? onTapDate,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1929),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cyan.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppColors.geistBold(9).copyWith(color: AppColors.cyan, letterSpacing: 1.0)),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: onTapTime,
            child: Row(
              children: [
                const Icon(Icons.access_time_rounded, color: AppColors.cyan, size: 16),
                const SizedBox(width: 6),
                Text(timeText, style: AppColors.soraBold(15).copyWith(color: Colors.white)),
              ],
            ),
          ),
          if (onTapDate != null) ...[
            const SizedBox(height: 4),
            GestureDetector(
              onTap: onTapDate,
              child: Text(
                dateText,
                style: AppColors.geistRegular(10).copyWith(
                  color: Colors.white60,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

