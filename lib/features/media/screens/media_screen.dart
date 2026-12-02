import 'package:flutter/material.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/features/media/screens/music_videos_screen.dart';
import 'package:dream_community_app/features/podcast/screens/podcast_screen.dart';
import 'package:dream_community_app/features/podcast/screens/podcast_apply_screen.dart';

class MediaScreen extends StatefulWidget {
  final int initialTab;
  final bool? hasCommunityAccess;
  const MediaScreen({super.key, this.initialTab = 0, this.hasCommunityAccess});

  @override
  State<MediaScreen> createState() => MediaScreenState();
}

class MediaScreenState extends State<MediaScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isSearchOpen = false;
  final TextEditingController _searchController = TextEditingController();

  final GlobalKey<MusicVideosScreenState> _musicVideosKey = GlobalKey<MusicVideosScreenState>();
  final GlobalKey<PodcastScreenState> _podcastKey = GlobalKey<PodcastScreenState>();

  @override
  void initState() {
    super.initState();
    final safeInitial = widget.initialTab.clamp(0, 1);
    _tabController = TabController(length: 2, vsync: this, initialIndex: safeInitial);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _onSearchChanged(String query) {
    _musicVideosKey.currentState?.setSearchQuery(query);
    _podcastKey.currentState?.setSearchQuery(query);
  }

  Future<void> refresh() async {
    switch (_tabController.index) {
      case 0:
        _musicVideosKey.currentState?.refresh();
        break;
      case 1:
        _podcastKey.currentState?.refresh();
        break;
    }
  }

  Future<void> refreshAccess() async {
    // Both Music Videos and Podcasts are open community media streams
    await refresh();
  }

  void changeTab(int index) {
    if (index >= 0 && index < 2) {
      _tabController.animateTo(index);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background, // 60% Dominant: Deep Space Obsidian (#051424)
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ── TOP HEADER (Pure Typographic & Actions, Zero Gradient) ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
              child: Row(
                children: [
                  Text(
                    'MEDIA',
                    style: AppColors.soraBold(24).copyWith(
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const Spacer(),
                  // "Be a Guest" Header Action (Visible on Podcast Tab)
                  if (_tabController.index == 1) ...[
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const PodcastApplyScreen()),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.mic_none_rounded, color: AppColors.cyan, size: 14),
                            const SizedBox(width: 5),
                            Text(
                              'Be a Guest',
                              style: AppColors.geistBold(11).copyWith(color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  // Search Toggle Icon Button
                  IconButton(
                    icon: Icon(
                      _isSearchOpen ? Icons.close_rounded : Icons.search_rounded,
                      color: _isSearchOpen ? AppColors.cyan : AppColors.textMuted,
                      size: 22,
                    ),
                    splashRadius: 20,
                    onPressed: () {
                      setState(() {
                        _isSearchOpen = !_isSearchOpen;
                        if (!_isSearchOpen) {
                          _searchController.clear();
                          _onSearchChanged('');
                        }
                      });
                    },
                  ),
                ],
              ),
            ),

            // ── EXPANDABLE MINIMALIST SEARCH BAR ──
            if (_isSearchOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.cyan.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: AppColors.cyan, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          onChanged: _onSearchChanged,
                          style: AppColors.geistMedium(13).copyWith(color: AppColors.textPrimary),
                          decoration: InputDecoration(
                            hintText: _tabController.index == 0
                                ? 'Search music videos...'
                                : 'Search podcast episodes...',
                            hintStyle: AppColors.geistMedium(13).copyWith(
                              color: AppColors.textMuted.withValues(alpha: 0.5),
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      if (_searchController.text.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                          child: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 16),
                        ),
                    ],
                  ),
                ),
              ),

            // ── 2 STREAM UNDERLINE TABS (Spotify / Apple Music Style) ──
            Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06), width: 1),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorColor: AppColors.cyan, // Electric Cyan Accent
                indicatorWeight: 2.5,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: AppColors.cyan,
                unselectedLabelColor: AppColors.textMuted.withValues(alpha: 0.6),
                labelStyle: AppColors.soraBold(13),
                unselectedLabelStyle: AppColors.geistMedium(13),
                labelPadding: const EdgeInsets.symmetric(horizontal: 12),
                tabs: const [
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.music_note_rounded, size: 15),
                        SizedBox(width: 6),
                        Text('Music Videos'),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.podcasts_rounded, size: 15),
                        SizedBox(width: 6),
                        Text('D.R.E.A.M. Podcast'),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── 2 STREAM TAB VIEWS ──
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  MusicVideosScreen(key: _musicVideosKey),
                  PodcastScreen(key: _podcastKey),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
