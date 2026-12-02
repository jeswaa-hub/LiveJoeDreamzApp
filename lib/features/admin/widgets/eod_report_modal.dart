import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/features/admin/services/time_tracking_service.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class EodReportModal extends StatefulWidget {
  final bool isPendingAutoClockout;
  final String? initialShiftNote;
  final VoidCallback onSubmitted;

  const EodReportModal({
    super.key,
    this.isPendingAutoClockout = false,
    this.initialShiftNote,
    required this.onSubmitted,
  });

  static void show(
    BuildContext context, {
    bool isPendingAutoClockout = false,
    String? initialShiftNote,
    required VoidCallback onSubmitted,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EodReportModal(
        isPendingAutoClockout: isPendingAutoClockout,
        initialShiftNote: initialShiftNote,
        onSubmitted: onSubmitted,
      ),
    );
  }

  @override
  State<EodReportModal> createState() => _EodReportModalState();
}

class _EodReportModalState extends State<EodReportModal> {
  final _tasksCompletedController = TextEditingController();
  final _tasksInProgressController = TextEditingController();
  final _blockersController = TextEditingController();
  final _tomorrowPlanController = TextEditingController();
  final _picker = ImagePicker();
  final List<XFile> _selectedPhotos = [];
  final List<Uint8List> _photoPreviews = [];

  bool _isSubmitting = false;
  bool _showOptional = false;

  @override
  void dispose() {
    _tasksCompletedController.dispose();
    _tasksInProgressController.dispose();
    _blockersController.dispose();
    _tomorrowPlanController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    try {
      final files = await _picker.pickMultiImage(imageQuality: 85);
      if (files.isEmpty) return;

      for (final file in files) {
        final bytes = await file.readAsBytes();
        if (mounted) {
          setState(() {
            _selectedPhotos.add(file);
            _photoPreviews.add(bytes);
          });
        }
      }
    } catch (_) {
      if (mounted) {
        AppToast.show(context, 'Could not open photo gallery.', type: ToastType.error);
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _selectedPhotos.removeAt(index);
      _photoPreviews.removeAt(index);
    });
  }

  Future<void> _submit() async {
    final completed = _tasksCompletedController.text.trim();
    if (completed.length < 5) {
      AppToast.show(
        context,
        'Please describe tasks completed (at least 5 characters).',
        type: ToastType.error,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final res = await TimeTrackingService().clockOutAndSubmitEod(
      tasksCompleted: completed,
      tasksInProgress: _tasksInProgressController.text,
      blockers: _blockersController.text,
      tomorrowPlan: _tomorrowPlanController.text,
      shiftNote: widget.initialShiftNote,
      photos: _selectedPhotos,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Clocked out cleanly!', type: ToastType.success);
      Navigator.pop(context);
      widget.onSubmitted();
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to submit EOD report.', type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.only(bottom: bottomInset),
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
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.cyan.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.assignment_turned_in_rounded, color: AppColors.cyan, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isPendingAutoClockout ? 'PENDING EOD REPORT' : 'END OF DAY REPORT',
                        style: AppColors.soraBold(15).copyWith(color: Colors.white, letterSpacing: 0.5),
                      ),
                      Text(
                        widget.isPendingAutoClockout
                            ? 'Complete your shift summary for auto clock-out'
                            : 'Log your accomplishments before clocking out',
                        style: AppColors.geistRegular(11).copyWith(color: Colors.white.withValues(alpha: 0.5)),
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
                  if (widget.isPendingAutoClockout)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B), size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Your weekly hours quota was reached and your timer stopped automatically.',
                              style: AppColors.geistMedium(11).copyWith(color: const Color(0xFFF59E0B)),
                            ),
                          ),
                        ],
                      ),
                    ),

                  _buildFieldLabel('TASKS COMPLETED TODAY *'),
                  const SizedBox(height: 8),
                  _buildTextArea(
                    controller: _tasksCompletedController,
                    hint: 'Summarize what you accomplished during this shift...',
                    maxLines: 4,
                  ),
                  const SizedBox(height: 16),

                  // Proof of work photos
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildFieldLabel('PROOF OF WORK PHOTOS (OPTIONAL)'),
                      GestureDetector(
                        onTap: _pickPhotos,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.cyan.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add_photo_alternate_outlined, size: 14, color: AppColors.cyan),
                              const SizedBox(width: 5),
                              Text('Add Photos', style: AppColors.geistBold(11).copyWith(color: AppColors.cyan)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_photoPreviews.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 76,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photoPreviews.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, idx) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                _photoPreviews[idx],
                                width: 76,
                                height: 76,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => _removePhoto(idx),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    color: Color(0xCC040A12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.close, size: 12, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Optional Notes Toggle (Hick's Law clean progressive disclosure)
                  GestureDetector(
                    onTap: () => setState(() => _showOptional = !_showOptional),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            _showOptional ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                            color: AppColors.cyan,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _showOptional ? 'Hide optional shift details' : 'Add blockers, in-progress & tomorrow plan',
                            style: AppColors.geistMedium(12).copyWith(color: AppColors.cyan),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_showOptional) ...[
                    const SizedBox(height: 12),
                    _buildFieldLabel('TASKS IN PROGRESS'),
                    const SizedBox(height: 6),
                    _buildTextArea(
                      controller: _tasksInProgressController,
                      hint: 'Ongoing items carrying over...',
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    _buildFieldLabel('BLOCKERS'),
                    const SizedBox(height: 6),
                    _buildTextArea(
                      controller: _blockersController,
                      hint: 'Anything blocking progress?',
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    _buildFieldLabel('TOMORROW PLAN'),
                    const SizedBox(height: 6),
                    _buildTextArea(
                      controller: _tomorrowPlanController,
                      hint: 'Top priority for next shift...',
                      maxLines: 2,
                    ),
                  ],

                  const SizedBox(height: 22),

                  // Dominant CTA
                  GestureDetector(
                    onTap: _isSubmitting ? null : _submit,
                    child: Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        color: _isSubmitting ? AppColors.cyan.withValues(alpha: 0.5) : AppColors.cyan,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: _isSubmitting
                            ? []
                            : [
                                BoxShadow(
                                  color: AppColors.cyan.withValues(alpha: 0.35),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                      ),
                      child: Center(
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF040A12)),
                              )
                            : Text(
                                widget.isPendingAutoClockout ? 'SUBMIT EOD REPORT' : 'SUBMIT EOD & CLOCK OUT',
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

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: AppColors.geistBold(10).copyWith(
        color: AppColors.cyan,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTextArea({
    required TextEditingController controller,
    required String hint,
    int maxLines = 3,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF040A12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: AppColors.geistRegular(13).copyWith(color: Colors.white),
        onTapOutside: (_) => FocusScope.of(context).unfocus(),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppColors.geistRegular(12).copyWith(color: Colors.white30),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(14),
        ),
      ),
    );
  }
}

