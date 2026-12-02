import 'package:flutter/material.dart';
import 'package:dream_community_app/core/config/api_config.dart';
import 'package:dream_community_app/core/models/time_tracking_model.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/features/admin/services/time_tracking_service.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class EodReportDetailModal extends StatefulWidget {
  final List<EodReportModel> reports;
  final int initialIndex;
  final bool isSuperAdmin;
  final VoidCallback onUpdated;

  const EodReportDetailModal({
    super.key,
    required this.reports,
    this.initialIndex = 0,
    required this.isSuperAdmin,
    required this.onUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    required List<EodReportModel> reports,
    int initialIndex = 0,
    required bool isSuperAdmin,
    required VoidCallback onUpdated,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EodReportDetailModal(
        reports: reports,
        initialIndex: initialIndex,
        isSuperAdmin: isSuperAdmin,
        onUpdated: onUpdated,
      ),
    );
  }

  @override
  State<EodReportDetailModal> createState() => _EodReportDetailModalState();
}

class _EodReportDetailModalState extends State<EodReportDetailModal> {
  final TimeTrackingService _service = TimeTrackingService();
  late List<EodReportModel> _reports;
  late int _currentIndex;
  bool _isMutating = false;

  @override
  void initState() {
    super.initState();
    _reports = List<EodReportModel>.from(widget.reports);
    _currentIndex = widget.initialIndex.clamp(0, (_reports.length - 1).clamp(0, 9999));
  }

  EodReportModel get _report => _reports[_currentIndex];

  String _formatDuration(int minutes) {
    if (minutes <= 0) return '0m';
    final hrs = minutes ~/ 60;
    final mins = minutes % 60;
    if (hrs > 0) return '${hrs}h ${mins}m';
    return '${mins}m';
  }

  Future<void> _markReviewed() async {
    if (_isMutating || _report.isReviewed) return;
    setState(() => _isMutating = true);
    final res = await _service.markEodReviewed(_report.id);
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      final updated = res['report'] as EodReportModel?;
      if (updated != null) {
        setState(() => _reports[_currentIndex] = updated);
      }
      AppToast.show(context, res['message'] ?? 'Marked as reviewed.', type: ToastType.success);
      widget.onUpdated();
    } else {
      AppToast.show(context, res['message'] ?? 'Could not update status.', type: ToastType.error);
    }
  }

  Future<void> _confirmAndDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0A1929),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Delete EOD Report?', style: AppColors.soraBold(15).copyWith(color: Colors.white)),
        content: Text(
          'Remove ${_report.userName}\'s EOD report (${_report.reportDate ?? ''})?',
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isMutating = true);
    final res = await _service.deleteEodReport(_report.id);
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Report deleted.', type: ToastType.success);
      Navigator.pop(context);
      widget.onUpdated();
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to delete.', type: ToastType.error);
    }
  }

  void _openPhotoLightbox(String resolvedUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                  child: Image.network(
                    resolvedUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (_, child, progress) {
                      if (progress == null) return child;
                      return const CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.5);
                    },
                    errorBuilder: (_, _, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.broken_image_outlined, color: Colors.white38, size: 48),
                        const SizedBox(height: 8),
                        Text('Unable to load image', style: AppColors.geistRegular(12).copyWith(color: Colors.white54)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: const Color(0xFF0A1929)),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    final shift = r.shift;
    final projColor = TimeTrackingProjectModel.parseColor(shift?.projectColor);
    final statusColor = r.isReviewed ? const Color(0xFF22C55E) : AppColors.cyan;
    final maxH = MediaQuery.of(context).size.height * 0.90;

    return Container(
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
            // Modal Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: projColor.withValues(alpha: 0.16),
                    child: Text(
                      r.userName.isNotEmpty ? r.userName[0].toUpperCase() : 'S',
                      style: AppColors.soraBold(14).copyWith(color: projColor),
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
                                r.userName,
                                style: AppColors.soraBold(15).copyWith(color: Colors.white),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                              ),
                              child: Text(
                                r.isReviewed ? 'REVIEWED' : 'SUBMITTED',
                                style: AppColors.geistBold(8).copyWith(color: statusColor),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          r.submittedAtLabel.isNotEmpty ? r.submittedAtLabel : (r.reportDate ?? ''),
                          style: AppColors.geistRegular(11).copyWith(color: Colors.white54),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (_reports.length > 1) ...[
                    IconButton(
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: _currentIndex > 0 ? Colors.white : Colors.white24,
                      ),
                      onPressed: _currentIndex > 0 ? () => setState(() => _currentIndex--) : null,
                    ),
                    Text(
                      '${_currentIndex + 1}/${_reports.length}',
                      style: AppColors.geistBold(11).copyWith(color: Colors.white60),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: _currentIndex < _reports.length - 1 ? Colors.white : Colors.white24,
                      ),
                      onPressed: _currentIndex < _reports.length - 1
                          ? () => setState(() => _currentIndex++)
                          : null,
                    ),
                  ],
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white60),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(color: Color(0x14FFFFFF), height: 1),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Shift Metadata Strip
                    if (shift != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1929),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: projColor.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(color: projColor, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    shift.projectName,
                                    style: AppColors.soraBold(12).copyWith(color: projColor),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: projColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _formatDuration(shift.totalWorkMinutes),
                                    style: AppColors.soraBold(11).copyWith(color: projColor),
                                  ),
                                ),
                              ],
                            ),
                            if (shift.clockInLabel != null || shift.totalBreakMinutes > 0) ...[
                              const SizedBox(height: 6),
                              Text(
                                '${shift.clockInLabel ?? '--'} - ${shift.clockOutLabel ?? 'Active'}  •  Break: ${shift.totalBreakMinutes}m',
                                style: AppColors.geistRegular(11).copyWith(color: Colors.white60),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // 1. Tasks Completed
                    _buildSectionCard(
                      title: '1. TASKS COMPLETED',
                      body: r.tasksCompleted,
                      accentColor: AppColors.cyan,
                    ),
                    const SizedBox(height: 12),

                    // 2. Work in Progress
                    if (r.tasksInProgress != null && r.tasksInProgress!.trim().isNotEmpty) ...[
                      _buildSectionCard(
                        title: '2. WORK IN PROGRESS',
                        body: r.tasksInProgress!.trim(),
                        accentColor: const Color(0xFFF59E0B),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 3. Blockers / Challenges
                    _buildSectionCard(
                      title: '3. BLOCKERS / CHALLENGES',
                      body: (r.blockers != null && r.blockers!.trim().isNotEmpty)
                          ? r.blockers!.trim()
                          : 'No blockers reported.',
                      accentColor: (r.blockers != null && r.blockers!.trim().isNotEmpty)
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF22C55E),
                      isMutedEmpty: r.blockers == null || r.blockers!.trim().isEmpty,
                    ),
                    const SizedBox(height: 12),

                    // 4. Tomorrow's Goals
                    if (r.tomorrowPlan != null && r.tomorrowPlan!.trim().isNotEmpty) ...[
                      _buildSectionCard(
                        title: '4. TOMORROW\'S GOALS',
                        body: r.tomorrowPlan!.trim(),
                        accentColor: const Color(0xFF22C55E),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 5. Proof of Work Photos
                    if (r.attachmentUrls.isNotEmpty) ...[
                      Text(
                        'PROOF OF WORK (${r.attachmentUrls.length})',
                        style: AppColors.geistBold(10).copyWith(color: Colors.white60, letterSpacing: 1.0),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 96,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: r.attachmentUrls.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, idx) {
                            final resolved = ApiConfig.resolveUrl(r.attachmentUrls[idx]) ?? r.attachmentUrls[idx];
                            return GestureDetector(
                              onTap: () => _openPhotoLightbox(resolved),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: 128,
                                  color: const Color(0xFF040A12),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.network(
                                        resolved,
                                        fit: BoxFit.cover,
                                        loadingBuilder: (_, child, progress) {
                                          if (progress == null) return child;
                                          return const Center(
                                            child: SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2),
                                            ),
                                          );
                                        },
                                        errorBuilder: (_, _, _) => const Center(
                                          child: Icon(Icons.broken_image_outlined, color: Colors.white30, size: 24),
                                        ),
                                      ),
                                      Positioned(
                                        right: 6,
                                        bottom: 6,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.65),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.zoom_in_rounded, color: AppColors.cyan, size: 14),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Footer Actions
            if (widget.isSuperAdmin) ...[
              const Divider(color: Color(0x14FFFFFF), height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: _isMutating ? null : _confirmAndDelete,
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                        ),
                        child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: (_isMutating || r.isReviewed) ? null : _markReviewed,
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: r.isReviewed
                                ? const Color(0xFF22C55E).withValues(alpha: 0.16)
                                : AppColors.cyan,
                            borderRadius: BorderRadius.circular(12),
                            border: r.isReviewed
                                ? Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.4))
                                : null,
                          ),
                          child: Center(
                            child: _isMutating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF040A12)),
                                  )
                                : Text(
                                    r.isReviewed
                                        ? 'REVIEWED${r.reviewerName != null ? " BY ${r.reviewerName!.toUpperCase()}" : ""}'
                                        : 'MARK AS REVIEWED',
                                    style: AppColors.soraBold(12).copyWith(
                                      color: r.isReviewed ? const Color(0xFF22C55E) : const Color(0xFF040A12),
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String body,
    required Color accentColor,
    bool isMutedEmpty = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF040A12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: isMutedEmpty ? 0.18 : 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 7, height: 7, decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle)),
              const SizedBox(width: 7),
              Text(
                title,
                style: AppColors.geistBold(10).copyWith(color: accentColor, letterSpacing: 0.9),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.only(left: 10),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: accentColor.withValues(alpha: 0.45), width: 2)),
            ),
            child: Text(
              body,
              style: AppColors.geistRegular(13).copyWith(
                color: isMutedEmpty ? Colors.white54 : Colors.white.withValues(alpha: 0.92),
                fontStyle: isMutedEmpty ? FontStyle.italic : FontStyle.normal,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

