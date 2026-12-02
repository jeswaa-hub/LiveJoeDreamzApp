import 'package:flutter/material.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/music_video_model.dart';
import 'package:dream_community_app/features/media/services/music_video_service.dart';
import 'package:dream_community_app/shared/widgets/skeleton.dart';
import 'package:dream_community_app/shared/widgets/dream_network_image.dart';
import 'package:dream_community_app/shared/widgets/video_detail_screen.dart';

class MusicVideosScreen extends StatefulWidget {
  const MusicVideosScreen({super.key});

  @override
  State<MusicVideosScreen> createState() => MusicVideosScreenState();
}

class MusicVideosScreenState extends State<MusicVideosScreen> {
  bool _isLoading = true;
  List<MusicVideoModel> _videos = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> refresh() async {
    await _loadData();
  }

  void setSearchQuery(String query) {
    if (mounted) setState(() => _searchQuery = query.toLowerCase());
  }

  Future<void> _loadData() async {
    final data = await MusicVideoService().getMusicVideos();
    if (mounted) {
      setState(() {
        _videos = data;
        _isLoading = false;
      });
    }
  }

  void _openPlayer(MusicVideoModel selected, List<MusicVideoModel> all) {
    final moreVideos = all
        .where((v) => v.id != selected.id)
        .map((v) => {
              'id': v.id,
              'title': v.title,
              'subtitle': v.artistName,
              'video_url': v.videoUrl ?? '',
              'thumbnail_url': v.thumbnailUrl,
              'duration': v.formattedDuration,
            })
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VideoDetailScreen(
          title: selected.title,
          subtitle: selected.artistName,
          videoUrl: selected.videoUrl ?? '',
          thumbnailUrl: selected.thumbnailUrl,
          moreVideos: moreVideos,
          videoType: 'music_video',
          videoId: selected.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: () async => await _loadData(),
        color: AppColors.cyan,
        backgroundColor: AppColors.surface,
        child: _isLoading
            ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                children: const [
                  SkeletonFeaturedCard(),
                  SizedBox(height: 20),
                  SkeletonVideoRow(),
                  SkeletonVideoRow(),
                  SkeletonVideoRow(),
                ],
              )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 380;
    final horizontalPadding = isSmallScreen ? 14.0 : 18.0;

    final filtered = _searchQuery.isEmpty
        ? _videos
        : _videos.where((v) =>
            v.title.toLowerCase().contains(_searchQuery) ||
            v.artistName.toLowerCase().contains(_searchQuery) ||
            (v.description?.toLowerCase().contains(_searchQuery) ?? false)
          ).toList();

    final featured = filtered.isNotEmpty ? filtered.first : null;
    final rest = filtered.length > 1 ? filtered.sublist(1) : <MusicVideoModel>[];

    return CustomScrollView(
      slivers: [
        // ── HERO SPOTLIGHT MUSIC VIDEO (Identical to Podcast Screen) ──
        if (featured != null) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, 16, horizontalPadding, 0),
              child: GestureDetector(
                onTap: () => _openPlayer(featured, filtered),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface, // Solid 30% structural surface, zero gradient!
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.surfaceBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 16:9 Thumbnail Header with Center Play Trigger
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _buildThumbnail(featured.thumbnailUrl),
                              Center(
                                child: Container(
                                  width: isSmallScreen ? 46 : 52,
                                  height: isSmallScreen ? 46 : 52,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.black.withValues(alpha: 0.6),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: AppColors.cyan,
                                    size: 28,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Solid Metadata Panel (No Gradient Overlay, No Badge Pill)
                      Padding(
                        padding: EdgeInsets.all(isSmallScreen ? 14 : 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '• LATEST RELEASE',
                                  style: AppColors.geistBold(10).copyWith(
                                    color: AppColors.cyan,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                if (featured.durationSeconds != null && featured.durationSeconds! > 0) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    featured.formattedDuration,
                                    style: AppColors.geistMedium(10).copyWith(
                                      color: AppColors.textMuted.withValues(alpha: 0.7),
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              featured.title,
                              style: AppColors.soraBold(isSmallScreen ? 15 : 17).copyWith(
                                color: Colors.white,
                                height: 1.25,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (featured.artistName.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                featured.artistName,
                                style: AppColors.geistMedium(12).copyWith(
                                  color: AppColors.textMuted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],

        // ── EMPTY STATE (Identical to Podcast Screen) ──
        if (filtered.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, 32, horizontalPadding, 110),
              child: Container(
                padding: EdgeInsets.symmetric(vertical: isSmallScreen ? 32 : 40, horizontal: 20),
                decoration: BoxDecoration(
                  color: AppColors.surface, // Solid 30% structural surface, zero gradient!
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.cyan.withValues(alpha: 0.2)),
                      ),
                      child: const Icon(Icons.music_video_rounded, color: AppColors.cyan, size: 24),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _searchQuery.isNotEmpty ? 'No Matching Videos' : 'No Music Videos Yet',
                      textAlign: TextAlign.center,
                      style: AppColors.soraBold(15),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _searchQuery.isNotEmpty
                          ? 'Try searching with different keywords.'
                          : 'New official music video releases from Joe Dreamz will appear here.',
                      textAlign: TextAlign.center,
                      style: AppColors.geistMedium(11).copyWith(color: AppColors.textMuted, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (rest.isNotEmpty) ...[
          // ── SECTION HEADER ──
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, 24, horizontalPadding, 0),
              child: Text(
                'ALL RELEASES',
                style: AppColors.geistBold(10).copyWith(color: AppColors.textMuted, letterSpacing: 2),
              ),
            ),
          ),
          // ── ALL MUSIC VIDEOS LIST ──
          SliverPadding(
            padding: EdgeInsets.fromLTRB(horizontalPadding, 12, horizontalPadding, 110),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final item = rest[index];
                  return _musicVideoCard(item, isSmallScreen, filtered);
                },
                childCount: rest.length,
              ),
            ),
          ),
        ] else ...[
          const SliverPadding(padding: EdgeInsets.only(bottom: 110)),
        ],
      ],
    );
  }

  Widget _buildThumbnail(String? url) {
    return DreamNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 600,
      placeholder: (_) => _defaultGradient(),
    );
  }

  Widget _defaultGradient() {
    return Container(
      color: AppColors.surface, // Solid color, zero gradient!
      child: Center(
        child: Icon(Icons.music_video_rounded, color: AppColors.cyan.withValues(alpha: 0.25), size: 36),
      ),
    );
  }

  Widget _musicVideoCard(MusicVideoModel item, bool isSmallScreen, List<MusicVideoModel> all) {
    return GestureDetector(
      onTap: () => _openPlayer(item, all),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface, // Solid 30% surface, zero gradient!
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: isSmallScreen ? 104 : 116,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.surfaceBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildThumbnail(item.thumbnailUrl),
                        Center(
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black.withValues(alpha: 0.6),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                            ),
                            child: const Icon(Icons.play_arrow_rounded, color: AppColors.cyan, size: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    style: AppColors.soraBold(isSmallScreen ? 13 : 14).copyWith(
                      color: Colors.white,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.artistName} • Music Video',
                    style: AppColors.geistMedium(11).copyWith(color: AppColors.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
