import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/widgets/dream_toast.dart';
import 'package:dream_community_app/core/models/journal_entry_model.dart';
import 'package:dream_community_app/features/journal/services/journal_entry_service.dart';

class JournalEntryFormModal extends StatefulWidget {
  final VoidCallback onSaved;
  final JournalEntryModel? entry;

  const JournalEntryFormModal({
    super.key,
    required this.onSaved,
    this.entry,
  });

  @override
  State<JournalEntryFormModal> createState() => _JournalEntryFormModalState();
}

class _JournalEntryFormModalState extends State<JournalEntryFormModal> {
  final _dreamCtrl = TextEditingController();
  final _destinationCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _energyCtrl = TextEditingController();
  final _amigosCtrl = TextEditingController();
  final _mindsetCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;
  bool _saveSuccess = false;
  double _uploadProgress = 0.0;
  String? _pickingFieldKey;

  final List<PickedMediaFile> _pickedMediaList = [];
  final List<int> _deleteMediaIds = [];

  @override
  void initState() {
    super.initState();
    if (widget.entry != null) {
      final e = widget.entry!;
      _dreamCtrl.text = e.dream ?? '';
      _destinationCtrl.text = e.destination ?? '';
      _reasonCtrl.text = e.reason ?? '';
      _energyCtrl.text = e.energy ?? '';
      _amigosCtrl.text = e.amigos ?? '';
      _mindsetCtrl.text = e.mindset ?? '';
      _selectedDate = DateTime.tryParse(e.entryDate) ?? DateTime.now();
    }
  }

  @override
  void dispose() {
    _dreamCtrl.dispose();
    _destinationCtrl.dispose();
    _reasonCtrl.dispose();
    _energyCtrl.dispose();
    _amigosCtrl.dispose();
    _mindsetCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickMediaFromGallery(String fieldKey) async {
    try {
      final picker = ImagePicker();
      final List<XFile> mediaFiles = await picker.pickMultipleMedia(imageQuality: 85);
      if (mediaFiles.isNotEmpty) {
        if (mounted) setState(() => _pickingFieldKey = fieldKey);
        int addedCount = 0;
        for (final file in mediaFiles) {
          final bytes = await file.readAsBytes();
          final ext = file.name.toLowerCase();
          final isVideo = ext.endsWith('.mp4') ||
              ext.endsWith('.mov') ||
              ext.endsWith('.avi') ||
              ext.endsWith('.webm') ||
              ext.endsWith('.mkv') ||
              file.mimeType?.contains('video') == true;
          if (!mounted) return;
          setState(() {
            _pickedMediaList.add(PickedMediaFile(
              bytes: bytes,
              fileName: file.name,
              isVideo: isVideo,
              fieldName: fieldKey,
            ));
          });
          addedCount++;
        }
        if (mounted) {
          setState(() => _pickingFieldKey = null);
          DreamToast.success(context, addedCount == 1 ? 'Media attached' : '$addedCount files attached');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _pickingFieldKey = null);
        DreamToast.error(context, 'Failed to pick media');
      }
    }
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.cyan,
              onPrimary: AppColors.background,
              surface: Color(0xFF0C1524),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _saveEntry() async {
    if (_dreamCtrl.text.trim().isEmpty) {
      DreamToast.error(context, 'Please write your dream title.');
      return;
    }

    setState(() {
      _isSaving = true;
      _saveSuccess = false;
      _uploadProgress = 0.0;
    });

    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    void handleProgress(int sent, int total) {
      if (total > 0 && mounted) {
        setState(() {
          _uploadProgress = (sent / total).clamp(0.0, 1.0);
        });
      }
    }

    final isEditing = widget.entry != null;
    final result = isEditing
        ? await JournalEntryService().updateEntry(
            id: widget.entry!.id,
            entryDate: dateStr,
            dream: _dreamCtrl.text.trim(),
            destination: _destinationCtrl.text.trim().isNotEmpty ? _destinationCtrl.text.trim() : null,
            reason: _reasonCtrl.text.trim().isNotEmpty ? _reasonCtrl.text.trim() : null,
            energy: _energyCtrl.text.trim().isNotEmpty ? _energyCtrl.text.trim() : null,
            amigos: _amigosCtrl.text.trim().isNotEmpty ? _amigosCtrl.text.trim() : null,
            mindset: _mindsetCtrl.text.trim().isNotEmpty ? _mindsetCtrl.text.trim() : null,
            mediaFiles: _pickedMediaList,
            deleteMediaIds: _deleteMediaIds,
            onSendProgress: handleProgress,
          )
        : await JournalEntryService().createEntry(
            entryDate: dateStr,
            dream: _dreamCtrl.text.trim(),
            destination: _destinationCtrl.text.trim().isNotEmpty ? _destinationCtrl.text.trim() : null,
            reason: _reasonCtrl.text.trim().isNotEmpty ? _reasonCtrl.text.trim() : null,
            energy: _energyCtrl.text.trim().isNotEmpty ? _energyCtrl.text.trim() : null,
            amigos: _amigosCtrl.text.trim().isNotEmpty ? _amigosCtrl.text.trim() : null,
            mindset: _mindsetCtrl.text.trim().isNotEmpty ? _mindsetCtrl.text.trim() : null,
            mediaFiles: _pickedMediaList,
            onSendProgress: handleProgress,
          );

    if (!mounted) return;

    if (result != null) {
      setState(() {
        _isSaving = false;
        _saveSuccess = true;
        _uploadProgress = 1.0;
      });
      DreamToast.success(context, isEditing ? 'Journal Entry Updated!' : 'Journal Entry Saved!');
      widget.onSaved();
      await Future.delayed(const Duration(milliseconds: 700));
      if (mounted) Navigator.pop(context);
    } else {
      setState(() {
        _isSaving = false;
        _uploadProgress = 0.0;
      });
      DreamToast.error(context, 'Failed to save entry. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.entry != null;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      margin: EdgeInsets.fromLTRB(10, 10, 10, 10 + bottomPadding),
      decoration: BoxDecoration(
        color: const Color(0xFFFDFDFB), // Authentic off-white paper page
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            // Top Dark Cosmic Header Banner matching Reference Image
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF070B19), Color(0xFF140D2B), Color(0xFF0C172E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                children: [
                  // Handle Bar
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'DREAM',
                                style: AppColors.soraBold(20).copyWith(
                                  color: AppColors.pink,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'JOURNAL',
                                style: AppColors.soraBold(20).copyWith(
                                  color: Colors.white,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'A DAILY WRITING EXPERIENCE',
                            style: AppColors.geistBold(9).copyWith(
                              color: AppColors.cyan,
                              letterSpacing: 1.8,
                            ),
                          ),
                        ],
                      ),

                      // Date Picker Box matching Reference Image
                      GestureDetector(
                        onTap: _selectDate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.cyan, width: 1.5),
                            boxShadow: [
                              BoxShadow(color: AppColors.cyan.withOpacity(0.3), blurRadius: 6),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DATE:',
                                style: AppColors.geistBold(8).copyWith(color: Colors.black87),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '${_selectedDate.month.toString().padLeft(2, '0')} / ${_selectedDate.day.toString().padLeft(2, '0')} / ${_selectedDate.year}',
                                style: AppColors.soraBold(11).copyWith(color: const Color(0xFF0F172A)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Paper Body with Ruled Paper Prompt Cards
            Expanded(
              child: Container(
                color: const Color(0xFFFDFDFB),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Exact Prompts & Questions with Per-Letter Photo & Video Uploads (Web Parity)
                      _buildPaperPromptBox(
                        fieldKey: 'dream',
                        letter: 'D',
                        title: 'DREAM',
                        question: 'WHAT IS MY DREAM?',
                        controller: _dreamCtrl,
                        accentColor: const Color(0xFFEAB308), // Gold/Yellow
                        badgeColor: const Color(0xFFFEF08A),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'destination',
                        letter: 'D',
                        title: 'DESTINATION',
                        question: 'WHAT DID I DO TODAY THAT MOVED ME CLOSER TO MY DESTINATION?',
                        controller: _destinationCtrl,
                        accentColor: const Color(0xFFCA8A04), // Darker Yellow
                        badgeColor: const Color(0xFFFEF08A),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'reason',
                        letter: 'R',
                        title: 'REASON',
                        question: "WHAT REMINDED ME OF THE REASON WHY I'M DOING THIS?",
                        controller: _reasonCtrl,
                        accentColor: const Color(0xFFEC4899), // Pink
                        badgeColor: const Color(0xFFFCE7F3),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'energy',
                        letter: 'E',
                        title: 'ENERGY',
                        question: 'WHAT DID I DO TO CONTRIBUTE TO MY ENERGY TODAY?',
                        controller: _energyCtrl,
                        accentColor: const Color(0xFF06B6D4), // Cyan
                        badgeColor: const Color(0xFFCFFAFE),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'amigos',
                        letter: 'A',
                        title: 'AMIGOS',
                        question: 'WHO WERE THE AMIGOS I ASSOCIATED WITH TODAY?',
                        controller: _amigosCtrl,
                        accentColor: const Color(0xFFEAB308), // Gold
                        badgeColor: const Color(0xFFFEF08A),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'mindset',
                        letter: 'M',
                        title: 'MINDSET',
                        question: 'WHAT DID I DO TO IMPROVE MY MINDSET TODAY?',
                        controller: _mindsetCtrl,
                        accentColor: const Color(0xFF3B82F6), // Ice Blue
                        badgeColor: const Color(0xFFDBEAFE),
                      ),

                      const SizedBox(height: 12),

                      // Save / Update Button with Live Upload Progress & Success State
                      GestureDetector(
                        onTap: (_isSaving || _saveSuccess) ? null : _saveEntry,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                          decoration: BoxDecoration(
                            color: _saveSuccess ? const Color(0xFF16A34A) : null,
                            gradient: _saveSuccess
                                ? null
                                : const LinearGradient(
                                    colors: [Color(0xFF070B19), Color(0xFF140D2B)],
                                  ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: (_saveSuccess ? const Color(0xFF16A34A) : Colors.black)
                                    .withValues(alpha: 0.22),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_saveSuccess)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                                    const SizedBox(width: 8),
                                    Text(
                                      isEditing ? 'UPDATED SUCCESSFULLY' : 'SAVED SUCCESSFULLY',
                                      style: AppColors.soraBold(13).copyWith(
                                        color: Colors.white,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ],
                                )
                              else if (_isSaving) ...[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: AppColors.cyan,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      _pickedMediaList.isNotEmpty
                                          ? 'UPLOADING MEDIA... ${(_uploadProgress * 100).round()}%'
                                          : (isEditing ? 'UPDATING ENTRY...' : 'SAVING ENTRY...'),
                                      style: AppColors.soraBold(12).copyWith(
                                        color: Colors.white,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                                if (_pickedMediaList.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: _uploadProgress > 0 ? _uploadProgress : null,
                                      minHeight: 4,
                                      backgroundColor: Colors.white.withValues(alpha: 0.15),
                                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.cyan),
                                    ),
                                  ),
                                ],
                              ] else
                                Text(
                                  isEditing ? 'SAVE' : 'SAVE JOURNAL ENTRY',
                                  style: AppColors.soraBold(13).copyWith(
                                    color: Colors.white,
                                    letterSpacing: 0.8,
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
            ),
          ],
        ),
      ),
    );
  }

  /// Ruled Notebook Paper Prompt Box with Per-Letter Photo & Video Uploads (Add & Edit Modal)
  Widget _buildPaperPromptBox({
    required String fieldKey,
    required String letter,
    required String title,
    required String question,
    required TextEditingController controller,
    required Color accentColor,
    required Color badgeColor,
  }) {
    final existingForField = widget.entry?.media
            .where((m) => m.fieldName == fieldKey && !_deleteMediaIds.contains(m.id))
            .toList() ??
        [];
    final pickedForField = _pickedMediaList.where((m) => m.fieldName == fieldKey).toList();
    final totalCount = existingForField.length + pickedForField.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.6), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title & Question Row matching Reference Image
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: accentColor.withValues(alpha: 0.5)),
                ),
                child: Center(
                  child: Text(
                    letter,
                    style: AppColors.soraBold(12).copyWith(color: accentColor),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: '$title : ',
                        style: AppColors.soraBold(12).copyWith(color: accentColor),
                      ),
                      TextSpan(
                        text: question,
                        style: AppColors.geistBold(10).copyWith(
                          color: const Color(0xFF1E293B),
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Ruled Notebook Paper Writing Area with Horizontal Lines
          Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: NotebookLinesPainter(
                    lineColor: const Color(0xFFCBD5E1),
                    lineHeight: 24.0,
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: TextField(
                  controller: controller,
                  maxLines: 3,
                  minLines: 2,
                  style: AppColors.hankenMedium(13).copyWith(
                    color: const Color(0xFF0F172A),
                    height: 1.85,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Write here...',
                    hintStyle: AppColors.hankenMedium(12).copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.only(top: 2, bottom: 4),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          Divider(height: 1, color: accentColor.withValues(alpha: 0.18)),
          const SizedBox(height: 8),

          // Per-Letter Gallery Upload Bar (Full Photos & Videos Access)
          Row(
            children: [
              _buildPerLetterMediaBtn(
                icon: Icons.photo_library_outlined,
                label: 'Gallery (Photos & Videos)',
                accentColor: accentColor,
                onTap: _pickingFieldKey == fieldKey ? () {} : () => _pickMediaFromGallery(fieldKey),
              ),
              const Spacer(),
              if (_pickingFieldKey == fieldKey)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Loading...',
                      style: AppColors.geistBold(10).copyWith(color: accentColor),
                    ),
                  ],
                )
              else if (totalCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 11, color: Color(0xFF16A34A)),
                      const SizedBox(width: 3),
                      Text(
                        '$totalCount',
                        style: AppColors.geistBold(10).copyWith(color: accentColor),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          // Per-Letter Media Preview Strip (Existing + Newly Picked)
          if (totalCount > 0) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 68,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ...existingForField.map((media) {
                    final isVideo = media.fileType == 'video';
                    return Container(
                      width: 68,
                      height: 68,
                      margin: const EdgeInsets.only(right: 8),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 68,
                              height: 68,
                              color: const Color(0xFF0F172A),
                              child: isVideo
                                  ? const Center(
                                      child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 28),
                                    )
                                  : Image.network(
                                      media.fileUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.white54,
                                        size: 22,
                                      ),
                                    ),
                            ),
                          ),
                          Positioned(
                            top: 3,
                            right: 3,
                            child: GestureDetector(
                              onTap: () => setState(() => _deleteMediaIds.add(media.id)),
                              child: Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close_rounded, size: 11, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  ...pickedForField.map((item) {
                    return Container(
                      width: 68,
                      height: 68,
                      margin: const EdgeInsets.only(right: 8),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 68,
                              height: 68,
                              color: const Color(0xFF0F172A),
                              child: item.isVideo
                                  ? Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.videocam_rounded, color: AppColors.cyan, size: 22),
                                        const SizedBox(height: 2),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: Text(
                                            'VIDEO',
                                            style: AppColors.geistBold(8).copyWith(color: Colors.white70),
                                            maxLines: 1,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Image.memory(
                                      Uint8List.fromList(item.bytes),
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          Positioned(
                            top: 3,
                            right: 3,
                            child: GestureDetector(
                              onTap: () => setState(() => _pickedMediaList.remove(item)),
                              child: Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close_rounded, size: 11, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPerLetterMediaBtn({
    required IconData icon,
    required String label,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accentColor.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: accentColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppColors.geistBold(10).copyWith(color: const Color(0xFF334155)),
            ),
          ],
        ),
      ),
    );
  }

}

/// CustomPainter for Painting Physical Notebook Horizontal Ruled Paper Lines
class NotebookLinesPainter extends CustomPainter {
  final Color lineColor;
  final double lineHeight;

  NotebookLinesPainter({
    required this.lineColor,
    required this.lineHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor.withOpacity(0.55)
      ..strokeWidth = 1.0;

    for (double y = lineHeight; y < size.height; y += lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
