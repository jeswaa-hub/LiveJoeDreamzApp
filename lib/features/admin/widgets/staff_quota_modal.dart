import 'package:flutter/material.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/time_tracking_model.dart';
import 'package:dream_community_app/features/admin/services/time_tracking_service.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class StaffQuotaModal extends StatefulWidget {
  final StaffTimeSettingModel staff;
  final List<TimeTrackingProjectModel> allProjects;
  final VoidCallback onSaved;

  const StaffQuotaModal({
    super.key,
    required this.staff,
    required this.allProjects,
    required this.onSaved,
  });

  static void show(
    BuildContext context, {
    required StaffTimeSettingModel staff,
    required List<TimeTrackingProjectModel> allProjects,
    required VoidCallback onSaved,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StaffQuotaModal(
        staff: staff,
        allProjects: allProjects,
        onSaved: onSaved,
      ),
    );
  }

  @override
  State<StaffQuotaModal> createState() => _StaffQuotaModalState();
}

class _StaffQuotaModalState extends State<StaffQuotaModal> {
  late int _weeklyHours;
  late bool _allowOvertime;
  late int _shiftReminderHours;
  late int _maxShiftHours;
  late List<int> _selectedProjectIds;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _weeklyHours = widget.staff.weeklyHoursLimit;
    _allowOvertime = widget.staff.allowOvertime;
    _shiftReminderHours = widget.staff.shiftReminderHours;
    _maxShiftHours = widget.staff.maxShiftHours;
    _selectedProjectIds = List<int>.from(widget.staff.assignedProjectIds);
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final res = await TimeTrackingService().updateStaffLimits(
      userId: widget.staff.id,
      weeklyHoursLimit: _weeklyHours.clamp(1, 168),
      allowOvertime: _allowOvertime,
      shiftReminderHours: _shiftReminderHours,
      maxShiftHours: _maxShiftHours,
      assignedProjectIds: _selectedProjectIds,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Limits updated.', type: ToastType.success);
      Navigator.pop(context);
      widget.onSaved();
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to update limits.', type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final workedHours = (widget.staff.workedMinutes / 60).toStringAsFixed(1);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      decoration: const BoxDecoration(
        color: Color(0xFF08121E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.tune_rounded, color: Color(0xFFF59E0B), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'STAFF QUOTA & LIMITS',
                        style: AppColors.soraBold(15).copyWith(color: Colors.white, letterSpacing: 0.5),
                      ),
                      Text(
                        '${widget.staff.name} • ${workedHours}h worked this week',
                        style: AppColors.geistRegular(11).copyWith(color: Colors.white.withValues(alpha: 0.55)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WEEKLY HOURS QUOTA',
                    style: AppColors.geistBold(10).copyWith(
                      color: const Color(0xFFF59E0B),
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Stepper Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A1929),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _stepperBtn(Icons.remove_rounded, () {
                          if (_weeklyHours > 1) setState(() => _weeklyHours -= 1);
                        }),
                        Column(
                          children: [
                            Text(
                              '$_weeklyHours hrs',
                              style: AppColors.soraBold(22).copyWith(color: Colors.white),
                            ),
                            Text(
                              'per calendar week',
                              style: AppColors.geistRegular(10).copyWith(color: Colors.white.withValues(alpha: 0.45)),
                            ),
                          ],
                        ),
                        _stepperBtn(Icons.add_rounded, () {
                          if (_weeklyHours < 168) setState(() => _weeklyHours += 1);
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Quick Presets
                  Row(
                    children: [20, 30, 40, 50].map((hrs) {
                      final active = _weeklyHours == hrs;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _weeklyHours = hrs),
                          child: Container(
                            margin: EdgeInsets.only(right: hrs == 50 ? 0 : 8),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: active ? AppColors.cyan : const Color(0xFF0A1929),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active ? AppColors.cyan : Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${hrs}h',
                              style: AppColors.geistBold(12).copyWith(
                                color: active ? const Color(0xFF040A12) : Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // Overtime Toggle
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A1929),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (_allowOvertime ? const Color(0xFF22C55E) : Colors.white)
                            .withValues(alpha: _allowOvertime ? 0.35 : 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Allow Overtime',
                                style: AppColors.soraBold(13).copyWith(color: Colors.white),
                              ),
                              Text(
                                _allowOvertime
                                    ? 'Staff can continue working beyond ${_weeklyHours}h'
                                    : 'Hard auto clock-out when ${_weeklyHours}h is reached',
                                style: AppColors.geistRegular(11).copyWith(color: Colors.white.withValues(alpha: 0.5)),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _allowOvertime,
                          activeThumbColor: const Color(0xFF22C55E),
                          onChanged: (val) => setState(() => _allowOvertime = val),
                        ),
                      ],
                    ),
                  ),

                  if (widget.allProjects.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'ASSIGNED PROJECTS (EMPTY = ALL ACCESSIBLE)',
                      style: AppColors.geistBold(10).copyWith(
                        color: AppColors.cyan,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.allProjects.map((project) {
                        final isSelected = _selectedProjectIds.contains(project.id);
                        final projColor = TimeTrackingProjectModel.parseColor(project.color);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedProjectIds.remove(project.id);
                              } else {
                                _selectedProjectIds.add(project.id);
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? projColor.withValues(alpha: 0.16)
                                  : const Color(0xFF0A1929),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected ? projColor : Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(color: projColor, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  project.name,
                                  style: AppColors.geistBold(11).copyWith(
                                    color: isSelected ? Colors.white : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 22),

                  GestureDetector(
                    onTap: _isSaving ? null : _save,
                    child: Container(
                      width: double.infinity,
                      height: 50,
                      decoration: BoxDecoration(
                        color: _isSaving ? AppColors.cyan.withValues(alpha: 0.5) : AppColors.cyan,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF040A12)),
                              )
                            : Text(
                                'SAVE TIME LIMITS',
                                style: AppColors.soraBold(13).copyWith(
                                  color: const Color(0xFF040A12),
                                  letterSpacing: 1.0,
                                ),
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
    );
  }

  Widget _stepperBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFF040A12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
        ),
        child: Icon(icon, color: AppColors.cyan, size: 20),
      ),
    );
  }
}

