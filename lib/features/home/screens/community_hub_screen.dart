import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/user_model.dart';
import 'package:dream_community_app/features/home/screens/home_content.dart';
import 'package:dream_community_app/features/media/screens/media_screen.dart';
import 'package:dream_community_app/features/journal/screens/journal_screen.dart';
import 'package:dream_community_app/features/book_club/screens/book_club_screen.dart';
import 'package:dream_community_app/features/profile/screens/profile_screen.dart';
import 'package:dream_community_app/features/admin/screens/admin_dashboard_screen.dart';
import 'package:dream_community_app/shared/widgets/tier_lock_modal.dart';
import 'package:dream_community_app/shared/widgets/curved_bubble_nav_bar.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';
import 'package:dream_community_app/core/services/pending_approval_sync_service.dart';
import 'package:dream_community_app/core/services/local_notification_service.dart';
import 'package:dream_community_app/core/services/quick_actions_service.dart';

class CommunityHubScreen extends StatefulWidget {
  final int initialIndex;

  const CommunityHubScreen({super.key, this.initialIndex = 0});

  @override
  State<CommunityHubScreen> createState() => _CommunityHubScreenState();
}

class _CommunityHubScreenState extends State<CommunityHubScreen> with WidgetsBindingObserver {
  late int _currentIndex;
  int _previousIndex = 0;
  bool _hasJournalAccess = false;
  bool _hasCommunityAccess = false;
  bool _isAdmin = false;
  bool _isJournalCoverActive = true;

  final GlobalKey<HomeContentState> _homeKey = GlobalKey<HomeContentState>();
  final GlobalKey<MediaScreenState> _mediaKey = GlobalKey<MediaScreenState>();
  final GlobalKey<JournalScreenState> _journalKey = GlobalKey<JournalScreenState>();
  final GlobalKey<BookClubScreenState> _bookClubKey = GlobalKey<BookClubScreenState>();
  final GlobalKey<ProfileScreenState> _profileKey = GlobalKey<ProfileScreenState>();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _previousIndex = widget.initialIndex;
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();

    // Start listening for live super admin approval & user update events
    PendingApprovalSyncService.instance.onAccessUnlocked.addListener(_onAccessUnlockedLive);
    PendingApprovalSyncService.instance.onUserDataUpdated.addListener(_onUserDataLiveUpdated);
    PendingApprovalSyncService.instance.checkExistingPending();
    PendingApprovalSyncService.instance.startHeartbeat();
    QuickActionsService.instance.pendingAction.addListener(_onQuickActionTriggered);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      LocalNotificationService.instance.checkAndConsumePendingRoute();
      _onQuickActionTriggered();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PendingApprovalSyncService.instance.onAccessUnlocked.removeListener(_onAccessUnlockedLive);
    PendingApprovalSyncService.instance.onUserDataUpdated.removeListener(_onUserDataLiveUpdated);
    QuickActionsService.instance.pendingAction.removeListener(_onQuickActionTriggered);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      PendingApprovalSyncService.instance.resumeHeartbeat();
      PendingApprovalSyncService.instance.syncNow();
      _checkPermissions();
      _syncActiveTab(_currentIndex);
      LocalNotificationService.instance.checkAndConsumePendingRoute();
      _onQuickActionTriggered();
    }
    // Keep heartbeat active in background when minimized in recent apps
  }

  Future<void> _onQuickActionTriggered() async {
    if (!mounted) return;
    final action = QuickActionsService.instance.pendingAction.value;
    if (action == null || action.isEmpty) return;

    // Ensure permissions are loaded before evaluating gated quick actions
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) return; // Keep pending until user logs in

    QuickActionsService.instance.consumeAction();
    if (!mounted) return;

    // Pop any pushed sub-routes back to the root hub before routing the shortcut
    Navigator.of(context).popUntil((route) => route.isFirst);

    switch (action) {
      case QuickActionsService.actionNewJournal:
        _switchTabDirect(2);
        await Future.delayed(const Duration(milliseconds: 140));
        if (mounted) {
          _journalKey.currentState?.openNewEntryFromShortcut();
        }
        break;
      case QuickActionsService.actionBookClub:
        if (_hasCommunityAccess || _isAdmin) {
          _switchTabDirect(3);
        } else {
          TierLockModal.show(context, featureName: 'D.R.E.A.M. Book Club');
        }
        break;
      case QuickActionsService.actionWatchMedia:
        _switchTabDirect(1);
        break;
      case QuickActionsService.actionNotifications:
        Navigator.of(context).pushNamed('/notifications');
        break;
    }
  }

  void _onUserDataLiveUpdated() {
    if (mounted) {
      _checkPermissions();
      _syncActiveTab(_currentIndex);
    }
  }

  void _onAccessUnlockedLive() {
    if (PendingApprovalSyncService.instance.onAccessUnlocked.value && mounted) {
      _checkPermissions();
      _homeKey.currentState?.refresh();
      _journalKey.currentState?.refresh();
      _bookClubKey.currentState?.refresh();
      AppToast.show(
        context,
        '🎉 Membership Approved! All features are now unlocked.',
        type: ToastType.success,
      );
    }
  }

  void _syncActiveTab(int index) {
    switch (index) {
      case 0:
        _homeKey.currentState?.refresh();
        break;
      case 1:
        _mediaKey.currentState?.refresh();
        break;
      case 2:
        _journalKey.currentState?.refresh();
        break;
      case 3:
        _bookClubKey.currentState?.refresh();
        break;
      case 4:
        _profileKey.currentState?.refresh();
        break;
    }
  }

  void _switchTabDirect(int index) {
    if (index == _currentIndex) {
      _syncActiveTab(index);
      return;
    }
    if (mounted) {
      setState(() {
        _previousIndex = _currentIndex;
        _currentIndex = index;
      });
      _syncActiveTab(index);
    }
  }

  Future<void> _checkPermissions() async {
    // 0. Immediate local pref fallback — set right after purchase
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (prefs.getBool('has_journal_access') == true && !_hasJournalAccess) {
        setState(() => _hasJournalAccess = true);
      }
    } catch (_) {}

    // 1. Immediate instant check from local cache to avoid UI lock lag
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataStr = prefs.getString('user_data');
      if (userDataStr != null) {
        final cachedUser = UserModel.fromJson(jsonDecode(userDataStr) as Map<String, dynamic>);
        if (mounted) {
          setState(() {
            _hasJournalAccess = cachedUser.hasJournalAccess;
            _hasCommunityAccess = cachedUser.hasCommunityAccess;
            _isAdmin = cachedUser.isAdmin;
          });
        }
      }
    } catch (_) {}

    // 3. Fresh user sync from API
    try {
      final user = await AuthService().getCurrentUser();
      if (user != null && mounted) {
        setState(() {
          _hasJournalAccess = user.hasJournalAccess;
          _hasCommunityAccess = user.hasCommunityAccess;
          _isAdmin = user.isAdmin;
        });
      }
    } catch (_) {}
  }

  void _onTabTapped(int index) {
    if (index == _currentIndex) {
      _syncActiveTab(index);
      return;
    }

    // Check Community Lock for Book Club (Index 3) - If not purchased, show modal
    if (index == 3 && !_hasCommunityAccess) {
      if (mounted) {
        TierLockModal.show(context, featureName: 'D.R.E.A.M Book Club');
      }
      return;
    }

    setState(() {
      _previousIndex = _currentIndex;
      _currentIndex = index;
      if (index == 2 && _hasJournalAccess) {
        _isJournalCoverActive = true;
      }
    });

    if (index == 2 && _hasJournalAccess) {
      _journalKey.currentState?.showCover();
    }

    // Auto re-sync active tab data upon switching
    _syncActiveTab(index);

    // Refresh permissions in background without blocking tab switch
    _checkPermissions();
  }

  @override
  Widget build(BuildContext context) {
    final bool hideNavBar = ((_currentIndex == 2 && !_hasJournalAccess) ||
        (_currentIndex == 2 && _isJournalCoverActive));

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _currentIndex != 0) {
          _onTabTapped(_previousIndex == 3 ? 0 : _previousIndex);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(
                index: _currentIndex,
                children: [
                  HomeContent(
                    key: _homeKey,
                    onProfileTap: () => _onTabTapped(4),
                    onNavigate: (index) => _onTabTapped(index),
                    onNavigateMedia: (mediaTab) {
                      _onTabTapped(1);
                      _mediaKey.currentState?.changeTab(mediaTab);
                    },
                  ),
                  MediaScreen(
                    key: _mediaKey,
                    initialTab: 0,
                    hasCommunityAccess: _hasCommunityAccess,
                  ),
                  JournalScreen(
                    key: _journalKey,
                    onNavigateHome: () => _switchTabDirect(0),
                    onJournalUnlocked: () {
                      _checkPermissions();
                    },
                    onCoverAnimationChanged: (isActive) {
                      if (mounted && _isJournalCoverActive != isActive) {
                        setState(() => _isJournalCoverActive = isActive);
                      }
                    },
                  ),
                  BookClubScreen(
                    key: _bookClubKey,
                    onNavigateHome: () =>
                        _onTabTapped(_previousIndex == 3 ? 0 : _previousIndex),
                  ),
                  ProfileScreen(
                    key: _profileKey,
                  ),
                ],
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeInOutCubic,
              left: 0,
              right: 0,
              bottom: hideNavBar ? -130.0 : 0.0,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                opacity: hideNavBar ? 0.0 : 1.0,
                child: IgnorePointer(
                  ignoring: hideNavBar,
                  child: CurvedBubbleNavBar(
                    currentIndex: _currentIndex,
                    onTap: _onTabTapped,
                    items: [
                      const CurvedBubbleNavItem(
                        outlineIcon: Icons.home_outlined,
                        filledIcon: Icons.home_rounded,
                        label: 'Home',
                      ),
                      const CurvedBubbleNavItem(
                        outlineIcon: Icons.play_circle_outline_rounded,
                        filledIcon: Icons.play_circle_fill_rounded,
                        label: 'Media',
                      ),
                      CurvedBubbleNavItem(
                        outlineIcon: Icons.menu_book_outlined,
                        filledIcon: Icons.menu_book_rounded,
                        label: 'Journal',
                        isLocked: !_hasJournalAccess,
                      ),
                      CurvedBubbleNavItem(
                        outlineIcon: Icons.auto_stories_outlined,
                        filledIcon: Icons.auto_stories_rounded,
                        label: 'Book Club',
                        isLocked: !_hasCommunityAccess,
                      ),
                      const CurvedBubbleNavItem(
                        outlineIcon: Icons.person_outline_rounded,
                        filledIcon: Icons.person_rounded,
                        label: 'Profile',
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Floating Return to Admin Console Pill for Authorized Admins
            if (_isAdmin && !hideNavBar)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                right: 14,
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                      (route) => false,
                    );
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D172A).withOpacity(0.92),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.cyan.withOpacity(0.4), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.cyan.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.shield_rounded, size: 14, color: AppColors.cyan),
                        const SizedBox(width: 5),
                        Text(
                          'Admin Console',
                          style: AppColors.geistBold(10).copyWith(
                            color: AppColors.cyan,
                            letterSpacing: 0.5,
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
}
