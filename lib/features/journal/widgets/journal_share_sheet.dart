import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/journal_entry_model.dart';
import 'package:dream_community_app/core/widgets/dream_toast.dart';
import 'package:dream_community_app/features/journal/screens/journal_entry_form_modal.dart';
import 'package:dream_community_app/features/journal/widgets/journal_video_thumbnail.dart';
import 'package:dream_community_app/features/journal/services/journal_video_collage_service.dart';

class JournalShareSheet extends StatefulWidget {
  final JournalEntryModel entry;

  const JournalShareSheet({super.key, required this.entry});

  static void show(BuildContext context, {required JournalEntryModel entry}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => JournalShareSheet(entry: entry),
    );
  }

  @override
  State<JournalShareSheet> createState() => _JournalShareSheetState();
}

class _JournalShareSheetState extends State<JournalShareSheet> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  final JournalVideoCollageService _collageService = JournalVideoCollageService();
  bool _isExporting = false;
  bool _isVideoMode = true;
  CollageResolution _selectedResolution = CollageResolution.standard720p;
  double _exportProgress = 0.0;
  String _exportStage = '';

  @override
  void dispose() {
    if (_isExporting && _isVideoMode) {
      _collageService.cancel();
    }
    super.dispose();
  }

  bool _isVideoMedia(JournalEntryMediaModel m) {
    final lowerUrl = m.fileUrl.toLowerCase();
    return m.fileType == 'video' ||
        lowerUrl.endsWith('.mp4') ||
        lowerUrl.endsWith('.mov') ||
        lowerUrl.endsWith('.webm') ||
        lowerUrl.endsWith('.mkv') ||
        lowerUrl.endsWith('.m4v');
  }

  String _formatDateSlash(String rawDate) {
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    final m = parsed.month.toString().padLeft(2, '0');
    final d = parsed.day.toString().padLeft(2, '0');
    return '$m / $d / ${parsed.year}';
  }

  String _buildPlainTextCaption() {
    final e = widget.entry;
    final buffer = StringBuffer();
    buffer.writeln('DREAM JOURNAL - ${_formatDateSlash(e.entryDate)}');
    buffer.writeln();
    if (e.dream != null && e.dream!.trim().isNotEmpty) {
      buffer.writeln('DREAM: ${e.dream!.trim()}');
    }
    if (e.destination != null && e.destination!.trim().isNotEmpty) {
      buffer.writeln('DESTINATION: ${e.destination!.trim()}');
    }
    if (e.reason != null && e.reason!.trim().isNotEmpty) {
      buffer.writeln('REASON: ${e.reason!.trim()}');
    }
    if (e.energy != null && e.energy!.trim().isNotEmpty) {
      buffer.writeln('ENERGY: ${e.energy!.trim()}');
    }
    if (e.amigos != null && e.amigos!.trim().isNotEmpty) {
      buffer.writeln('AMIGOS: ${e.amigos!.trim()}');
    }
    if (e.mindset != null && e.mindset!.trim().isNotEmpty) {
      buffer.writeln('MINDSET: ${e.mindset!.trim()}');
    }
    buffer.writeln();
    buffer.write('#LiveJoeDreamz #DREAMJournal');
    return buffer.toString().trim();
  }

  Future<void> _shareJournal() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _cardBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Unable to capture journal card');
      }

      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Unable to encode PNG');
      }

      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final cardPath = '${tempDir.path}/dream_journal_${widget.entry.id}_$ts.png';
      final cardFile = File(cardPath);
      await cardFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(cardFile.path, mimeType: 'image/png')],
          text: _buildPlainTextCaption(),
          subject: 'DREAM Journal - ${_formatDateSlash(widget.entry.entryDate)}',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) {
        DreamToast.error(context, 'Failed to prepare share');
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _shareVideoCollage() async {
    if (_isExporting) return;
    setState(() {
      _isExporting = true;
      _exportProgress = 0.02;
      _exportStage = 'Preparing scenes...';
    });

    try {
      final mp4File = await _collageService.exportVideoCollage(
        entry: widget.entry,
        resolution: _selectedResolution,
        templateStyle: CollageTemplateStyle.editorial,
        dateLabel: _formatDateSlash(widget.entry.entryDate),
        onProgress: (progress, stage) {
          if (mounted) {
            setState(() {
              _exportProgress = progress;
              _exportStage = stage;
            });
          }
        },
      );

      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(mp4File.path, mimeType: 'video/mp4')],
          text: _buildPlainTextCaption(),
          subject: 'DREAM Journal Video - ${_formatDateSlash(widget.entry.entryDate)}',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      if (mounted) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('cancel')) {
          DreamToast.info(context, 'Video export cancelled');
        } else {
          DreamToast.error(context, 'Failed to render video collage');
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _exportProgress = 0.0;
          _exportStage = '';
        });
      }
    }
  }

  Future<void> _cancelVideoExport() async {
    await _collageService.cancel();
    if (mounted) {
      setState(() {
        _isExporting = false;
        _exportProgress = 0.0;
        _exportStage = '';
      });
    }
  }

  Future<void> _copyText() async {
    await Clipboard.setData(ClipboardData(text: _buildPlainTextCaption()));
    if (mounted) {
      DreamToast.success(context, 'Journal text copied');
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final formattedDate = _formatDateSlash(entry.entryDate);

    final hasDream = entry.dream != null && entry.dream!.trim().isNotEmpty;
    final hasDestination = entry.destination != null && entry.destination!.trim().isNotEmpty;
    final hasReason = entry.reason != null && entry.reason!.trim().isNotEmpty;
    final hasEnergy = entry.energy != null && entry.energy!.trim().isNotEmpty;
    final hasAmigos = entry.amigos != null && entry.amigos!.trim().isNotEmpty;
    final hasMindset = entry.mindset != null && entry.mindset!.trim().isNotEmpty;

    const knownLetterFields = {'destination', 'reason', 'energy', 'amigos', 'mindset'};
    final dreamMedia = entry.media
        .where((m) => m.fieldName == 'dream' || !knownLetterFields.contains(m.fieldName))
        .toList();
    final destinationMedia = entry.media.where((m) => m.fieldName == 'destination').toList();
    final reasonMedia = entry.media.where((m) => m.fieldName == 'reason').toList();
    final energyMedia = entry.media.where((m) => m.fieldName == 'energy').toList();
    final amigosMedia = entry.media.where((m) => m.fieldName == 'amigos').toList();
    final mindsetMedia = entry.media.where((m) => m.fieldName == 'mindset').toList();

    final showDream = hasDream || dreamMedia.isNotEmpty;
    final showDestination = hasDestination || destinationMedia.isNotEmpty;
    final showReason = hasReason || reasonMedia.isNotEmpty;
    final showEnergy = hasEnergy || energyMedia.isNotEmpty;
    final showAmigos = hasAmigos || amigosMedia.isNotEmpty;
    final showMindset = hasMindset || mindsetMedia.isNotEmpty;
    final hasAnyContent =
        showDream || showDestination || showReason || showEnergy || showAmigos || showMindset;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1929),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Minimalist Sheet Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Share Journal',
                    style: AppColors.soraBold(17).copyWith(color: const Color(0xFFF4F7FA)),
                  ),
                  IconButton(
                    onPressed: _isExporting ? null : () => Navigator.pop(context),
                    splashRadius: 20,
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF7B91A8), size: 20),
                  ),
                ],
              ),
            ),

            // Clean 2-Option Mode Switcher (Video Collage MP4 vs Story Card PNG)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF051424),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _isExporting ? null : () => setState(() => _isVideoMode = true),
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: _isVideoMode ? AppColors.cyan : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.movie_creation_outlined,
                                size: 15,
                                color: _isVideoMode
                                    ? const Color(0xFF051424)
                                    : const Color(0xFF8BA3B8),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Video Collage',
                                style: AppColors.soraBold(12).copyWith(
                                  color: _isVideoMode
                                      ? const Color(0xFF051424)
                                      : const Color(0xFF8BA3B8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: _isExporting ? null : () => setState(() => _isVideoMode = false),
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: !_isVideoMode ? AppColors.cyan : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.image_outlined,
                                size: 15,
                                color: !_isVideoMode
                                    ? const Color(0xFF051424)
                                    : const Color(0xFF8BA3B8),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Story Card',
                                style: AppColors.soraBold(12).copyWith(
                                  color: !_isVideoMode
                                      ? const Color(0xFF051424)
                                      : const Color(0xFF8BA3B8),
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
            ),

            if (_isVideoMode)
              _buildVideoCollagePanel(entry, formattedDate)
            else
            // Scrollable Authentic D.R.E.A.M Journal Page Preview (Captured as PNG)
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: RepaintBoundary(
                    key: _cardBoundaryKey,
                    child: Container(
                      width: double.infinity,
                      color: const Color(0xFFFDFDFB),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Exact D.R.E.A.M Journal Cosmic Header Banner (Flush Top)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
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
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'DREAM',
                                            style: AppColors.soraBold(18).copyWith(
                                              color: AppColors.pink,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'JOURNAL',
                                            style: AppColors.soraBold(18).copyWith(
                                              color: Colors.white,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'A DAILY WRITING EXPERIENCE',
                                        style: AppColors.geistBold(8.5).copyWith(
                                          color: AppColors.cyan,
                                          letterSpacing: 1.6,
                                        ),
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
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.cyan, width: 1.5),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'DATE:',
                                        style: AppColors.geistBold(7.5).copyWith(color: Colors.black87),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        formattedDate,
                                        style: AppColors.soraBold(10.5).copyWith(
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Exact Ruled Paper Prompt Cards + Per-Letter Photos & Videos Underneath
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showDream)
                                  _buildJournalPaperBox(
                                    letter: 'D',
                                    title: 'DREAM',
                                    question: 'WHAT IS MY DREAM?',
                                    content: hasDream ? entry.dream! : '',
                                    media: dreamMedia,
                                    accentColor: const Color(0xFFEAB308),
                                    badgeColor: const Color(0xFFFEF08A),
                                  ),
                                if (showDestination)
                                  _buildJournalPaperBox(
                                    letter: 'D',
                                    title: 'DESTINATION',
                                    question: 'WHAT DID I DO TODAY THAT MOVED ME CLOSER TO MY DESTINATION?',
                                    content: hasDestination ? entry.destination! : '',
                                    media: destinationMedia,
                                    accentColor: const Color(0xFFCA8A04),
                                    badgeColor: const Color(0xFFFEF08A),
                                  ),
                                if (showReason)
                                  _buildJournalPaperBox(
                                    letter: 'R',
                                    title: 'REASON',
                                    question: "WHAT REMINDED ME OF THE REASON WHY I'M DOING THIS?",
                                    content: hasReason ? entry.reason! : '',
                                    media: reasonMedia,
                                    accentColor: const Color(0xFFEC4899),
                                    badgeColor: const Color(0xFFFCE7F3),
                                  ),
                                if (showEnergy)
                                  _buildJournalPaperBox(
                                    letter: 'E',
                                    title: 'ENERGY',
                                    question: 'WHAT DID I DO TO CONTRIBUTE TO MY ENERGY TODAY?',
                                    content: hasEnergy ? entry.energy! : '',
                                    media: energyMedia,
                                    accentColor: const Color(0xFF06B6D4),
                                    badgeColor: const Color(0xFFCFFAFE),
                                  ),
                                if (showAmigos)
                                  _buildJournalPaperBox(
                                    letter: 'A',
                                    title: 'AMIGOS',
                                    question: 'WHO WERE THE AMIGOS I ASSOCIATED WITH TODAY?',
                                    content: hasAmigos ? entry.amigos! : '',
                                    media: amigosMedia,
                                    accentColor: const Color(0xFFEAB308),
                                    badgeColor: const Color(0xFFFEF08A),
                                  ),
                                if (showMindset)
                                  _buildJournalPaperBox(
                                    letter: 'M',
                                    title: 'MINDSET',
                                    question: 'WHAT DID I DO TO IMPROVE MY MINDSET TODAY?',
                                    content: hasMindset ? entry.mindset! : '',
                                    media: mindsetMedia,
                                    accentColor: const Color(0xFF3B82F6),
                                    badgeColor: const Color(0xFFDBEAFE),
                                  ),
                                if (!hasAnyContent)
                                  _buildJournalPaperBox(
                                    letter: 'D',
                                    title: 'DREAM',
                                    question: 'WHAT IS MY DREAM?',
                                    content: '(No text recorded for this entry)',
                                    accentColor: const Color(0xFFEAB308),
                                    badgeColor: const Color(0xFFFEF08A),
                                  ),

                                // Subtle Footer Watermark
                                Padding(
                                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'LIVEJOEDREAMZ',
                                        style: AppColors.geistBold(9).copyWith(
                                          color: const Color(0xFF64748B),
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                      Text(
                                        'joedreamz.com',
                                        style: AppColors.geistMedium(9).copyWith(
                                          color: const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Minimalist Bottom Action Area
            // Live Video Export Progress Bar + Cancel (while compiling MP4)
            if (_isExporting && _isVideoMode)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF051424),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cyan.withValues(alpha: 0.28)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _exportStage.isNotEmpty ? _exportStage : 'Rendering video...',
                              style: AppColors.geistMedium(12).copyWith(color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${(_exportProgress * 100).round()}%',
                            style: AppColors.soraBold(12).copyWith(color: AppColors.cyan),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _exportProgress.clamp(0.02, 1.0),
                          minHeight: 5,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.cyan),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Primary Action Row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _isExporting
                            ? (_isVideoMode ? _cancelVideoExport : null)
                            : (_isVideoMode ? _shareVideoCollage : _shareJournal),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: (_isExporting && _isVideoMode)
                              ? const Color(0xFF1E293B)
                              : AppColors.cyan,
                          foregroundColor: (_isExporting && _isVideoMode)
                              ? Colors.white
                              : const Color(0xFF051424),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: _isExporting
                            ? (_isVideoMode
                                ? const Icon(Icons.close_rounded, size: 18)
                                : const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF051424),
                                    ),
                                  ))
                            : Icon(
                                _isVideoMode ? Icons.movie_filter_rounded : Icons.ios_share_rounded,
                                size: 18,
                              ),
                        label: Text(
                          _isExporting
                              ? (_isVideoMode ? 'Cancel Export' : 'Preparing...')
                              : (_isVideoMode ? 'Create & Share Video' : 'Share'),
                          style: AppColors.soraBold(14).copyWith(
                            color: (_isExporting && _isVideoMode)
                                ? Colors.white
                                : const Color(0xFF051424),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _isExporting ? null : _copyText,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFF4F7FA),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Icon(Icons.copy_rounded, size: 18, color: Color(0xFF94A3B8)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoCollagePanel(JournalEntryModel entry, String formattedDate) {
    final scenes = JournalVideoCollageService.buildSceneDescriptors(entry);
    final totalPhotos = entry.media.where((m) => !m.isVideo).length;
    final totalVideos = entry.media.where((m) => m.isVideo).length;

    return Flexible(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Scene Sequence Preview Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF051424),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${scenes.length} ${scenes.length == 1 ? 'SCENE' : 'SCENES'} · 9:16 MP4',
                        style: AppColors.geistBold(10.5).copyWith(
                          color: AppColors.cyan,
                          letterSpacing: 1.1,
                        ),
                      ),
                      Text(
                        formattedDate,
                        style: AppColors.geistMedium(11).copyWith(color: const Color(0xFF7B91A8)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: scenes.map((s) {
                      final color = Color(s['accentColor'] as int);
                      final imgs = (s['imageUrls'] as List).length;
                      final vids = (s['videoUrls'] as List).length;
                      final mediaTag = vids > 0
                          ? '${vids}v${imgs > 0 ? ' · ${imgs}p' : ''}'
                          : (imgs > 0 ? '${imgs}p' : 'Text');
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: color.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${s['title']}',
                              style: AppColors.soraBold(11.5).copyWith(color: Colors.white),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              mediaTag,
                              style: AppColors.geistMedium(10.5).copyWith(color: color),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    totalVideos > 0 || totalPhotos > 0
                        ? '$totalPhotos ${totalPhotos == 1 ? 'photo' : 'photos'} · $totalVideos ${totalVideos == 1 ? 'live video' : 'live videos'} · Dynamic captions'
                        : 'Editorial text scenes · Dynamic captions',
                    style: AppColors.geistMedium(11.5).copyWith(color: const Color(0xFF7B91A8)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // User-Selectable Export Resolution
            Text(
              'EXPORT RESOLUTION',
              style: AppColors.geistBold(10.5).copyWith(
                color: const Color(0xFF7B91A8),
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: CollageResolution.values.map((res) {
                final selected = _selectedResolution == res;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: res == CollageResolution.hd1080p ? 0 : 8,
                    ),
                    child: GestureDetector(
                      onTap: _isExporting ? null : () => setState(() => _selectedResolution = res),
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.cyan.withValues(alpha: 0.14)
                              : const Color(0xFF051424),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? AppColors.cyan
                                : Colors.white.withValues(alpha: 0.08),
                            width: selected ? 1.3 : 1.0,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              res.label,
                              style: AppColors.soraBold(13.5).copyWith(
                                color: selected ? AppColors.cyan : Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              res.subtitle,
                              style: AppColors.geistMedium(10).copyWith(
                                color: selected
                                    ? AppColors.cyan.withValues(alpha: 0.85)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJournalPaperBox({
    required String letter,
    required String title,
    required String question,
    required String content,
    List<JournalEntryMediaModel> media = const [],
    required Color accentColor,
    required Color badgeColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.6), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: accentColor.withValues(alpha: 0.5)),
                ),
                alignment: Alignment.center,
                child: Text(
                  letter,
                  style: AppColors.soraBold(11).copyWith(color: accentColor),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: '$title : ',
                        style: AppColors.soraBold(11.5).copyWith(color: accentColor),
                      ),
                      TextSpan(
                        text: question,
                        style: AppColors.geistBold(9.5).copyWith(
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
          if (content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: NotebookLinesPainter(
                      lineColor: const Color(0xFFCBD5E1),
                      lineHeight: 22.0,
                    ),
                  ),
                ),
                Container(
                  constraints: const BoxConstraints(minHeight: 42),
                  width: double.infinity,
                  padding: const EdgeInsets.only(top: 2, bottom: 2),
                  child: Text(
                    content,
                    style: AppColors.hankenMedium(12.5).copyWith(
                      color: const Color(0xFF0F172A),
                      height: 1.75,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (media.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: media.map((m) {
                final isVideo = _isVideoMedia(m);
                return Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(10),
                    border: isVideo
                        ? null
                        : Border.all(
                            color: accentColor.withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: isVideo
                      ? JournalVideoThumbnail(
                          videoUrl: m.fileUrl,
                          playIconSize: 20,
                          showVideoLabel: true,
                        )
                      : Image.network(
                          m.fileUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(Icons.broken_image_rounded, color: Colors.white54, size: 20),
                          ),
                        ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
