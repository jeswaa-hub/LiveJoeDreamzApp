import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_compress/video_compress.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/widgets/dream_toast.dart';
import 'package:dream_community_app/core/models/journal_entry_model.dart';
import 'package:dream_community_app/features/journal/services/journal_entry_service.dart';
import 'package:dream_community_app/features/journal/widgets/journal_media_gallery_viewer.dart';
import 'package:dream_community_app/features/journal/widgets/journal_video_thumbnail.dart';

class _UploadingMediaTask {
  final String id;
  final String fieldName;
  final String fileName;
  final String originalPath;
  final bool isVideo;
  String status; // 'compressing', 'uploading', 'failed'
  double progress; // 0.0 to 1.0
  String? errorMessage;
  CancelToken cancelToken;

  _UploadingMediaTask({
    required this.id,
    required this.fieldName,
    required this.fileName,
    required this.originalPath,
    required this.isVideo,
    this.status = 'uploading',
    this.progress = 0.0,
    CancelToken? cancelToken,
  }) : cancelToken = cancelToken ?? CancelToken();
}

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
  bool _didUploadAnyMedia = false;

  int? _activeEntryId;
  int _taskSeq = 0;
  Future<void> _uploadQueue = Future.value();

  final List<JournalEntryMediaModel> _uploadedMedia = [];
  final List<_UploadingMediaTask> _uploadingTasks = [];
  final List<int> _deleteMediaIds = [];

  bool get _hasActiveUploads => _uploadingTasks.any(
        (t) => t.status == 'compressing' || t.status == 'uploading',
      );

  @override
  void initState() {
    super.initState();
    if (widget.entry != null) {
      final e = widget.entry!;
      _activeEntryId = e.id;
      _dreamCtrl.text = e.dream ?? '';
      _destinationCtrl.text = e.destination ?? '';
      _reasonCtrl.text = e.reason ?? '';
      _energyCtrl.text = e.energy ?? '';
      _amigosCtrl.text = e.amigos ?? '';
      _mindsetCtrl.text = e.mindset ?? '';
      _selectedDate = DateTime.tryParse(e.entryDate) ?? DateTime.now();
      _uploadedMedia.addAll(e.media);
    }
  }

  @override
  void dispose() {
    for (final task in _uploadingTasks) {
      if (!task.cancelToken.isCancelled) {
        task.cancelToken.cancel('Modal closed');
      }
    }
    _dreamCtrl.dispose();
    _destinationCtrl.dispose();
    _reasonCtrl.dispose();
    _energyCtrl.dispose();
    _amigosCtrl.dispose();
    _mindsetCtrl.dispose();
    super.dispose();
  }

  bool _isVideoFile(XFile file) {
    final lower = file.name.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.3gp') ||
        file.mimeType?.contains('video') == true;
  }

  Future<void> _pickMediaFromGallery(String fieldKey) async {
    try {
      final picker = ImagePicker();
      // Disk-backed picking with photo compression (zero readAsBytes in RAM)
      final List<XFile> mediaFiles = await picker.pickMultipleMedia(
        imageQuality: 78,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (mediaFiles.isEmpty || !mounted) return;

      final List<_UploadingMediaTask> newTasks = [];
      for (final file in mediaFiles) {
        final isVideo = _isVideoFile(file);
        newTasks.add(
          _UploadingMediaTask(
            id: '${++_taskSeq}_${DateTime.now().millisecondsSinceEpoch}',
            fieldName: fieldKey,
            fileName: file.name,
            originalPath: file.path,
            isVideo: isVideo,
            status: isVideo ? 'compressing' : 'uploading',
            progress: 0.0,
          ),
        );
      }

      setState(() {
        _uploadingTasks.addAll(newTasks);
      });

      for (final task in newTasks) {
        _enqueueUpload(task);
      }
    } catch (e) {
      if (mounted) {
        DreamToast.error(context, 'Failed to pick media');
      }
    }
  }

  Future<void> _showCameraCaptureOptions(String fieldKey) async {
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF0A1929),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Capture with Camera',
                  style: AppColors.soraBold(15).copyWith(color: Colors.white),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(sheetCtx, 'photo'),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF051424),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.cyan.withValues(alpha: 0.30),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.photo_camera_rounded,
                                color: AppColors.cyan,
                                size: 26,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Take Photo',
                                style: AppColors.soraBold(13).copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(sheetCtx, 'video'),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF051424),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.cyan.withValues(alpha: 0.30),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam_rounded,
                                color: AppColors.cyan,
                                size: 26,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Record Video',
                                style: AppColors.soraBold(13).copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || choice == null) return;
    await _captureFromCamera(fieldKey, isVideo: choice == 'video');
  }

  Future<void> _captureFromCamera(String fieldKey, {required bool isVideo}) async {
    try {
      final picker = ImagePicker();
      final XFile? file = isVideo
          ? await picker.pickVideo(
              source: ImageSource.camera,
              maxDuration: const Duration(minutes: 3),
            )
          : await picker.pickImage(
              source: ImageSource.camera,
              imageQuality: 78,
              maxWidth: 1600,
              maxHeight: 1600,
            );

      if (file == null || !mounted) return;

      final task = _UploadingMediaTask(
        id: '${++_taskSeq}_${DateTime.now().millisecondsSinceEpoch}',
        fieldName: fieldKey,
        fileName: file.name,
        originalPath: file.path,
        isVideo: isVideo,
        status: isVideo ? 'compressing' : 'uploading',
        progress: 0.0,
      );

      setState(() {
        _uploadingTasks.add(task);
      });
      _enqueueUpload(task);
    } on PlatformException catch (e) {
      if (!mounted) return;
      final code = e.code.toLowerCase();
      if (code.contains('camera') || code.contains('denied') || code.contains('permission')) {
        DreamToast.error(
          context,
          'Camera permission is required. Please enable it in your device Settings.',
        );
      } else {
        DreamToast.error(context, 'Unable to open camera. Please try again.');
      }
    } catch (_) {
      if (mounted) {
        DreamToast.error(context, 'Failed to capture media');
      }
    }
  }

  void _enqueueUpload(_UploadingMediaTask task) {
    _uploadQueue = _uploadQueue.then((_) => _processAndUploadTask(task));
  }

  Future<void> _processAndUploadTask(_UploadingMediaTask task) async {
    if (!mounted || task.cancelToken.isCancelled) return;
    if (!_uploadingTasks.contains(task)) return;

    String uploadPath = task.originalPath;
    String uploadFileName = task.fileName;

    // Step 1: On-device video compression (prevents iOS OOM & GoDaddy size limits)
    if (task.isVideo) {
      if (mounted) {
        setState(() {
          task.status = 'compressing';
          task.progress = 0.0;
          task.errorMessage = null;
        });
      }

      final subscription = VideoCompress.compressProgress$.subscribe((percent) {
        if (mounted && !task.cancelToken.isCancelled && task.status == 'compressing') {
          setState(() {
            task.progress = (percent / 100.0).clamp(0.0, 1.0);
          });
        }
      });

      try {
        final info = await VideoCompress.compressVideo(
          task.originalPath,
          quality: VideoQuality.MediumQuality,
          deleteOrigin: false,
          includeAudio: true,
        );
        if (info != null && info.path != null && info.path!.isNotEmpty) {
          uploadPath = info.path!;
          final dotIdx = uploadFileName.lastIndexOf('.');
          if (dotIdx > 0) {
            uploadFileName = '${uploadFileName.substring(0, dotIdx)}.mp4';
          } else {
            uploadFileName = '$uploadFileName.mp4';
          }
        }
      } catch (e) {
        debugPrint('Video compression skipped, falling back to original: $e');
      } finally {
        subscription.unsubscribe();
      }
    }

    if (!mounted || task.cancelToken.isCancelled) return;
    if (!_uploadingTasks.contains(task)) return;

    // Step 2: Immediate per-file disk-streamed upload with live progress bar
    setState(() {
      task.status = 'uploading';
      task.progress = 0.0;
      task.errorMessage = null;
    });

    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final res = await JournalEntryService().uploadSingleMedia(
      entryId: _activeEntryId,
      entryDate: dateStr,
      fieldName: task.fieldName,
      filePath: uploadPath,
      fileName: uploadFileName,
      cancelToken: task.cancelToken,
      onSendProgress: (sent, total) {
        if (total > 0 && mounted && !task.cancelToken.isCancelled) {
          setState(() {
            task.progress = (sent / total).clamp(0.0, 1.0);
          });
        }
      },
    );

    if (!mounted) return;
    if (task.cancelToken.isCancelled) return;

    if (res != null) {
      // Pre-cache real video thumbnail from the local file so it renders instantly after upload
      if (task.isVideo) {
        try {
          final thumbBytes = await VideoCompress.getByteThumbnail(
            uploadPath,
            quality: 70,
          );
          if (thumbBytes != null && thumbBytes.isNotEmpty) {
            JournalVideoThumbnail.cacheFrame(res.media.fileUrl, thumbBytes);
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _activeEntryId = res.entryId;
        _uploadedMedia.add(res.media);
        _uploadingTasks.remove(task);
        _didUploadAnyMedia = true;
      });
    } else {
      setState(() {
        task.status = 'failed';
        task.errorMessage = 'Upload failed';
      });
    }
  }

  void _retryTask(_UploadingMediaTask task) {
    setState(() {
      task.cancelToken = CancelToken();
      task.status = task.isVideo ? 'compressing' : 'uploading';
      task.progress = 0.0;
      task.errorMessage = null;
    });
    _enqueueUpload(task);
  }

  void _cancelOrRemoveTask(_UploadingMediaTask task) {
    if (!task.cancelToken.isCancelled) {
      task.cancelToken.cancel('Cancelled by user');
    }
    setState(() {
      _uploadingTasks.remove(task);
    });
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

  void _handleClose() {
    if (_isSaving) return;
    if (_didUploadAnyMedia && !_saveSuccess) {
      widget.onSaved();
    }
    Navigator.pop(context);
  }

  Future<void> _saveEntry() async {
    if (_dreamCtrl.text.trim().isEmpty) {
      DreamToast.error(context, 'Please write your dream title.');
      return;
    }

    if (_hasActiveUploads) {
      DreamToast.error(context, 'Please wait for media uploads to finish.');
      return;
    }

    setState(() {
      _isSaving = true;
      _saveSuccess = false;
    });

    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final isEditing = widget.entry != null;
    final result = _activeEntryId != null
        ? await JournalEntryService().updateEntry(
            id: _activeEntryId!,
            entryDate: dateStr,
            dream: _dreamCtrl.text.trim(),
            destination: _destinationCtrl.text.trim().isNotEmpty ? _destinationCtrl.text.trim() : null,
            reason: _reasonCtrl.text.trim().isNotEmpty ? _reasonCtrl.text.trim() : null,
            energy: _energyCtrl.text.trim().isNotEmpty ? _energyCtrl.text.trim() : null,
            amigos: _amigosCtrl.text.trim().isNotEmpty ? _amigosCtrl.text.trim() : null,
            mindset: _mindsetCtrl.text.trim().isNotEmpty ? _mindsetCtrl.text.trim() : null,
            mediaFiles: const [],
            deleteMediaIds: _deleteMediaIds,
          )
        : await JournalEntryService().createEntry(
            entryDate: dateStr,
            dream: _dreamCtrl.text.trim(),
            destination: _destinationCtrl.text.trim().isNotEmpty ? _destinationCtrl.text.trim() : null,
            reason: _reasonCtrl.text.trim().isNotEmpty ? _reasonCtrl.text.trim() : null,
            energy: _energyCtrl.text.trim().isNotEmpty ? _energyCtrl.text.trim() : null,
            amigos: _amigosCtrl.text.trim().isNotEmpty ? _amigosCtrl.text.trim() : null,
            mindset: _mindsetCtrl.text.trim().isNotEmpty ? _mindsetCtrl.text.trim() : null,
            mediaFiles: const [],
          );

    if (!mounted) return;

    if (result != null) {
      setState(() {
        _isSaving = false;
        _saveSuccess = true;
      });
      DreamToast.success(context, isEditing ? 'Journal Entry Updated!' : 'Journal Entry Saved!');
      widget.onSaved();
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) Navigator.pop(context);
    } else {
      setState(() {
        _isSaving = false;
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
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            // Top Dark Cosmic Header Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 14, 16, 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF070B19), Color(0xFF140D2B), Color(0xFF0C172E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Bare Left Arrow Icon beside DREAM JOURNAL
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _isSaving ? null : _handleClose,
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(4, 8, 10, 8),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Date Picker Box
                  GestureDetector(
                    onTap: _selectDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.cyan, width: 1.5),
                        boxShadow: [
                          BoxShadow(color: AppColors.cyan.withValues(alpha: 0.3), blurRadius: 6),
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
            ),

            // Paper Body with Ruled Paper Prompt Cards
            Expanded(
              child: Container(
                color: const Color(0xFFFDFDFB),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _buildPaperPromptBox(
                        fieldKey: 'dream',
                        letter: 'D',
                        title: 'DREAM',
                        question: 'WHAT IS MY DREAM?',
                        controller: _dreamCtrl,
                        accentColor: const Color(0xFFEAB308),
                        badgeColor: const Color(0xFFFEF08A),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'destination',
                        letter: 'D',
                        title: 'DESTINATION',
                        question: 'WHAT DID I DO TODAY THAT MOVED ME CLOSER TO MY DESTINATION?',
                        controller: _destinationCtrl,
                        accentColor: const Color(0xFFCA8A04),
                        badgeColor: const Color(0xFFFEF08A),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'reason',
                        letter: 'R',
                        title: 'REASON',
                        question: "WHAT REMINDED ME OF THE REASON WHY I'M DOING THIS?",
                        controller: _reasonCtrl,
                        accentColor: const Color(0xFFEC4899),
                        badgeColor: const Color(0xFFFCE7F3),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'energy',
                        letter: 'E',
                        title: 'ENERGY',
                        question: 'WHAT DID I DO TO CONTRIBUTE TO MY ENERGY TODAY?',
                        controller: _energyCtrl,
                        accentColor: const Color(0xFF06B6D4),
                        badgeColor: const Color(0xFFCFFAFE),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'amigos',
                        letter: 'A',
                        title: 'AMIGOS',
                        question: 'WHO WERE THE AMIGOS I ASSOCIATED WITH TODAY?',
                        controller: _amigosCtrl,
                        accentColor: const Color(0xFFEAB308),
                        badgeColor: const Color(0xFFFEF08A),
                      ),
                      _buildPaperPromptBox(
                        fieldKey: 'mindset',
                        letter: 'M',
                        title: 'MINDSET',
                        question: 'WHAT DID I DO TO IMPROVE MY MINDSET TODAY?',
                        controller: _mindsetCtrl,
                        accentColor: const Color(0xFF3B82F6),
                        badgeColor: const Color(0xFFDBEAFE),
                      ),

                      const SizedBox(height: 12),

                      // Save / Update Button
                      GestureDetector(
                        onTap: (_isSaving || _saveSuccess || _hasActiveUploads) ? null : _saveEntry,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                          decoration: BoxDecoration(
                            color: _saveSuccess
                                ? const Color(0xFF16A34A)
                                : (_hasActiveUploads ? const Color(0xFF475569) : null),
                            gradient: (_saveSuccess || _hasActiveUploads)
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
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_saveSuccess) ...[
                                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  isEditing ? 'UPDATED SUCCESSFULLY' : 'SAVED SUCCESSFULLY',
                                  style: AppColors.soraBold(13).copyWith(
                                    color: Colors.white,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ] else if (_isSaving) ...[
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
                                  isEditing ? 'UPDATING ENTRY...' : 'SAVING ENTRY...',
                                  style: AppColors.soraBold(12).copyWith(
                                    color: Colors.white,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ] else if (_hasActiveUploads) ...[
                                const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.cyan,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'UPLOADING MEDIA...',
                                  style: AppColors.soraBold(12).copyWith(
                                    color: Colors.white,
                                    letterSpacing: 0.6,
                                  ),
                                ),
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

  /// Ruled Notebook Paper Prompt Box with Per-Letter Immediate Photo & Video Uploads
  Widget _buildPaperPromptBox({
    required String fieldKey,
    required String letter,
    required String title,
    required String question,
    required TextEditingController controller,
    required Color accentColor,
    required Color badgeColor,
  }) {
    final uploadedForField = _uploadedMedia
        .where((m) => m.fieldName == fieldKey && !_deleteMediaIds.contains(m.id))
        .toList();
    final tasksForField = _uploadingTasks.where((t) => t.fieldName == fieldKey).toList();
    final activeTasksForField = tasksForField
        .where((t) => t.status == 'compressing' || t.status == 'uploading')
        .toList();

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
          // Title & Question Row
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

          // Ruled Notebook Paper Writing Area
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

          // Per-Letter Gallery & Direct Camera Upload Bar
          Row(
            children: [
              _buildPerLetterMediaBtn(
                icon: Icons.photo_library_outlined,
                label: 'Gallery',
                accentColor: accentColor,
                onTap: () => _pickMediaFromGallery(fieldKey),
              ),
              const SizedBox(width: 8),
              _buildPerLetterMediaBtn(
                icon: Icons.photo_camera_outlined,
                label: 'Camera',
                accentColor: accentColor,
                onTap: () => _showCameraCaptureOptions(fieldKey),
              ),
              const Spacer(),
              if (activeTasksForField.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 11,
                      height: 11,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${activeTasksForField.length} uploading',
                      style: AppColors.geistBold(10).copyWith(color: accentColor),
                    ),
                  ],
                )
              else if (uploadedForField.isNotEmpty)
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
                        '${uploadedForField.length}',
                        style: AppColors.geistBold(10).copyWith(color: accentColor),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          // Live Per-File Compression & Upload Progress Bars (Immediate on Pick)
          if (tasksForField.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...tasksForField.map((task) => _buildUploadProgressTile(task, accentColor)),
          ],

          // Per-Letter Uploaded Media Preview Strip
          if (uploadedForField.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 68,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: uploadedForField.map((media) {
                  final lowerUrl = media.fileUrl.toLowerCase();
                  final isVideo = media.fileType == 'video' ||
                      lowerUrl.endsWith('.mp4') ||
                      lowerUrl.endsWith('.mov') ||
                      lowerUrl.endsWith('.webm') ||
                      lowerUrl.endsWith('.mkv') ||
                      lowerUrl.endsWith('.m4v');
                  final visibleAll = _uploadedMedia
                      .where((m) => !_deleteMediaIds.contains(m.id))
                      .toList();
                  final tapIndex = visibleAll.indexWhere((m) => m.id == media.id);
                  return Container(
                    width: 68,
                    height: 68,
                    margin: const EdgeInsets.only(right: 8),
                    child: Stack(
                      children: [
                        GestureDetector(
                          onTap: () {
                            JournalMediaGalleryViewer.show(
                              context,
                              mediaList: visibleAll,
                              initialIndex: tapIndex >= 0 ? tapIndex : 0,
                            );
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 68,
                              height: 68,
                              color: const Color(0xFF0F172A),
                              child: isVideo
                                  ? JournalVideoThumbnail(
                                      videoUrl: media.fileUrl,
                                      playIconSize: 22,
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
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUploadProgressTile(_UploadingMediaTask task, Color accentColor) {
    final isFailed = task.status == 'failed';
    final isCompressing = task.status == 'compressing';
    final pct = (task.progress * 100).round();

    final String statusLabel = isFailed
        ? (task.errorMessage ?? 'Upload failed')
        : isCompressing
            ? (pct > 0 ? 'Compressing video... $pct%' : 'Compressing video...')
            : (pct > 0 ? 'Uploading... $pct%' : 'Uploading...');

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isFailed ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isFailed
              ? const Color(0xFFFCA5A5)
              : accentColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isFailed
                    ? Icons.error_outline_rounded
                    : (task.isVideo ? Icons.videocam_rounded : Icons.image_outlined),
                size: 14,
                color: isFailed ? const Color(0xFFDC2626) : accentColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  task.fileName,
                  style: AppColors.geistBold(10).copyWith(color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              if (isFailed) ...[
                GestureDetector(
                  onTap: () => _retryTask(task),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Retry',
                      style: AppColors.geistBold(9).copyWith(color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ] else ...[
                Text(
                  statusLabel,
                  style: AppColors.geistBold(9).copyWith(color: const Color(0xFF475569)),
                ),
                const SizedBox(width: 6),
              ],
              GestureDetector(
                onTap: () => _cancelOrRemoveTask(task),
                child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF64748B)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isFailed)
            Text(
              statusLabel,
              style: AppColors.hankenMedium(10).copyWith(color: const Color(0xFFDC2626)),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: task.progress > 0 ? task.progress : null,
                minHeight: 4,
                backgroundColor: const Color(0xFFE2E8F0),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isCompressing ? const Color(0xFF6366F1) : accentColor,
                ),
              ),
            ),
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
      ..color = lineColor.withValues(alpha: 0.55)
      ..strokeWidth = 1.0;

    for (double y = lineHeight; y < size.height; y += lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
