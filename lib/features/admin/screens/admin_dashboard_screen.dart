import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/user_model.dart';
import 'package:dream_community_app/core/models/admin_dashboard_model.dart';
import 'package:dream_community_app/core/models/time_tracking_model.dart';
import 'package:dream_community_app/features/admin/services/admin_service.dart';
import 'package:dream_community_app/features/admin/widgets/admin_dashboard_charts.dart';
import 'package:dream_community_app/features/admin/widgets/admin_dashboard_skeleton.dart';
import 'package:dream_community_app/features/admin/widgets/admin_user_roles_sheet.dart';
import 'package:dream_community_app/features/admin/widgets/time_tracker_workspace_view.dart';
import 'package:dream_community_app/features/journal/screens/journal_screen.dart';
import 'package:dream_community_app/features/media/screens/media_screen.dart';
import 'package:dream_community_app/features/profile/screens/profile_screen.dart';
import 'package:dream_community_app/shared/widgets/curved_bubble_nav_bar.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/core/services/quick_actions_service.dart';

enum _AdminTabKey { dashboard, tracker, roles, journal }

class AdminDashboardScreen extends StatefulWidget {
  final int initialTab;

  const AdminDashboardScreen({super.key, this.initialTab = 0});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final AdminService _adminService = AdminService();
  final AuthService _authService = AuthService();
  final GlobalKey<TimeTrackerWorkspaceViewState> _trackerKey = GlobalKey<TimeTrackerWorkspaceViewState>();
  final GlobalKey<JournalScreenState> _journalKey = GlobalKey<JournalScreenState>();

  int _currentIndex = 0;
  AdminDashboardModel? _data;
  UserModel? _currentUser;
  bool _isLoading = true;
  String? _errorMessage;
  Timer? _liveTicker;
  bool _isJournalCoverActive = true;

  // Approvals tab filter
  String _approvalFilter = 'all'; // 'all', 'tier_purchase', 'merch_order'

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
    _loadCurrentUser();
    _loadDashboardData();
    // Ticker every minute to refresh live clock durations
    _liveTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    QuickActionsService.instance.pendingAction.addListener(_onQuickActionTriggered);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onQuickActionTriggered();
    });
  }

  @override
  void dispose() {
    QuickActionsService.instance.pendingAction.removeListener(_onQuickActionTriggered);
    _liveTicker?.cancel();
    super.dispose();
  }

  Future<void> _onQuickActionTriggered() async {
    if (!mounted) return;
    final action = QuickActionsService.instance.consumeAction();
    if (action == null || action.isEmpty) return;

    Navigator.of(context).popUntil((route) => route.isFirst);

    switch (action) {
      case QuickActionsService.actionNewJournal:
        _switchToTabKey(_AdminTabKey.journal);
        await Future.delayed(const Duration(milliseconds: 140));
        if (mounted) {
          _journalKey.currentState?.openNewEntryFromShortcut();
        }
        break;
      case QuickActionsService.actionBookClub:
        Navigator.of(context).pushNamed('/book-club');
        break;
      case QuickActionsService.actionWatchMedia:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                backgroundColor: AppColors.background,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                title: Text('Media', style: AppColors.soraBold(16)),
              ),
              body: const MediaScreen(),
            ),
          ),
        );
        break;
      case QuickActionsService.actionNotifications:
        Navigator.of(context).pushNamed('/notifications');
        break;
    }
  }

  Future<void> _loadCurrentUser() async {
    final user = await _authService.getCurrentUser();
    if (user != null && mounted) {
      setState(() => _currentUser = user);
    }
  }

  Future<void> _loadDashboardData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    _loadCurrentUser();
    final data = await _adminService.getDashboardStats();
    if (mounted) {
      setState(() {
        _isLoading = false;
        if (data != null) {
          _data = data;
        } else {
          _errorMessage = 'Failed to load executive admin statistics. Pull to retry.';
        }
      });
    }
  }

  String _formatElapsed(int? epoch) {
    if (epoch == null || epoch <= 0) return '0m';
    final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final diffSec = (nowEpoch - epoch).clamp(0, 86400 * 7);
    final hours = diffSec ~/ 3600;
    final minutes = (diffSec % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  String _formatCurrency(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return '\$$whole.${parts[1]}';
  }

  bool _hasPerm(String key) {
    if (_data != null) return _data!.user.hasPermission(key);
    if (_currentUser != null) return _currentUser!.hasAdminPermission(key);
    return true;
  }

  List<_AdminTabKey> get _visibleTabKeys {
    if (_data == null && _currentUser == null) {
      return const [
        _AdminTabKey.dashboard,
        _AdminTabKey.tracker,
        _AdminTabKey.roles,
        _AdminTabKey.journal,
      ];
    }
    final isSuper = _data?.user.isSuperAdmin ?? _currentUser?.isSuperAdmin ?? false;
    final list = <_AdminTabKey>[];
    if (_hasPerm('dashboard')) list.add(_AdminTabKey.dashboard);
    if (_hasPerm('time_tracking') || _hasPerm('time_tracking_manage')) {
      list.add(_AdminTabKey.tracker);
    }
    if (isSuper || _hasPerm('role_management') || _hasPerm('users')) {
      list.add(_AdminTabKey.roles);
    }
    if (_hasPerm('dream_journal')) list.add(_AdminTabKey.journal);
    return list;
  }

  void _openApprovalsModal(bool isSuper) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: Color(0xFF051424),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: _buildApprovalsView(isSuper, setModalState),
        ),
      ),
    );
  }

  void _switchToTabKey(_AdminTabKey key) {
    final idx = _visibleTabKeys.indexOf(key);
    if (idx != -1) {
      _onTabTapped(idx);
    }
  }

  void _onTabTapped(int index) {
    final tabs = _visibleTabKeys;
    if (index < 0 || index >= tabs.length || index == _currentIndex) return;
    final targetKey = tabs[index];
    setState(() {
      _currentIndex = index;
      if (targetKey == _AdminTabKey.journal) {
        _isJournalCoverActive = true;
      }
    });
    if (targetKey == _AdminTabKey.dashboard) {
      _loadDashboardData();
    } else if (targetKey == _AdminTabKey.tracker) {
      _trackerKey.currentState?.refresh();
    } else if (targetKey == _AdminTabKey.journal) {
      _journalKey.currentState?.showCover();
    }
  }

  CurvedBubbleNavItem _navItemForKey(_AdminTabKey key) {
    switch (key) {
      case _AdminTabKey.dashboard:
        return const CurvedBubbleNavItem(
          outlineIcon: Icons.home_outlined,
          filledIcon: Icons.home_rounded,
          label: 'Dashboard',
        );
      case _AdminTabKey.tracker:
        return const CurvedBubbleNavItem(
          outlineIcon: Icons.access_time_outlined,
          filledIcon: Icons.access_time_filled_rounded,
          label: 'Tracker',
        );
      case _AdminTabKey.roles:
        return const CurvedBubbleNavItem(
          outlineIcon: Icons.manage_accounts_outlined,
          filledIcon: Icons.manage_accounts_rounded,
          label: 'Roles',
        );
      case _AdminTabKey.journal:
        return const CurvedBubbleNavItem(
          outlineIcon: Icons.menu_book_outlined,
          filledIcon: Icons.menu_book_rounded,
          label: 'Journal',
        );
    }
  }

  Widget _buildTabBody(_AdminTabKey key, bool isSuper) {
    switch (key) {
      case _AdminTabKey.dashboard:
        return _buildRedesignedDashboardView(isSuper);
      case _AdminTabKey.tracker:
        return TimeTrackerWorkspaceView(
          key: _trackerKey,
          onTrackerChanged: _loadDashboardData,
        );
      case _AdminTabKey.roles:
        return AdminUserRolesSheet(
          embedded: true,
          onRoleUpdated: _loadDashboardData,
        );
      case _AdminTabKey.journal:
        return JournalScreen(
          key: _journalKey,
          onNavigateHome: () => _onTabTapped(0),
          onCoverAnimationChanged: (isActive) {
            if (mounted && _isJournalCoverActive != isActive) {
              setState(() => _isJournalCoverActive = isActive);
            }
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSuper = _data?.user.isSuperAdmin ?? _currentUser?.isSuperAdmin ?? false;
    final tabs = _visibleTabKeys;

    if (tabs.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF051424),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline_rounded, color: AppColors.cyan, size: 46),
                  const SizedBox(height: 14),
                  Text(
                    'No Mobile Tabs Assigned',
                    style: AppColors.soraBold(16).copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ask a Super Admin to enable mobile permissions for your role.',
                    textAlign: TextAlign.center,
                    style: AppColors.geistRegular(12).copyWith(color: Colors.white54),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.cyan,
                      foregroundColor: const Color(0xFF040A12),
                    ),
                    onPressed: _loadDashboardData,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Refresh Access'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final safeIndex = _currentIndex.clamp(0, tabs.length - 1);
    final activeKey = tabs[safeIndex];
    final bool hideNavBar = (activeKey == _AdminTabKey.journal && _isJournalCoverActive);

    return Scaffold(
      backgroundColor: const Color(0xFF051424),
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: safeIndex,
              children: tabs.map((k) => _buildTabBody(k, isSuper)).toList(),
            ),
          ),

          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOutCubic,
            left: 0,
            right: 0,
            bottom: hideNavBar ? -120.0 : 0.0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              opacity: hideNavBar ? 0.0 : 1.0,
              child: IgnorePointer(
                ignoring: hideNavBar,
                child: CurvedBubbleNavBar(
                  key: ValueKey('admin_nav_${tabs.map((e) => e.name).join('_')}'),
                  currentIndex: safeIndex,
                  onTap: _onTabTapped,
                  items: tabs.map(_navItemForKey).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // TAB 0: REDESIGNED EXECUTIVE DASHBOARD (CLEAN & PURPOSE-DRIVEN)
  // =========================================================================
  Widget _buildRedesignedDashboardView(bool isSuper) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.cyan,
        backgroundColor: const Color(0xFF0A1929),
        onRefresh: _loadDashboardData,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. Minimalist Left-Aligned Header with Profile Avatar Button
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isSuper ? 'Super Admin' : 'Admin',
                            style: AppColors.soraBold(22).copyWith(
                              color: const Color(0xFFF4F7FA),
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _data?.user.name.isNotEmpty == true
                                ? 'Welcome back, ${_data!.user.name}'
                                : 'Operations overview',
                            style: AppColors.geistMedium(12).copyWith(
                              color: const Color(0xFF7B91A8),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Clean Profile Avatar Button
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ProfileScreen(showBackButton: true),
                          ),
                        ).then((_) {
                          if (!mounted) return;
                          _loadCurrentUser();
                          _loadDashboardData();
                        });
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0A1929),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                            width: 1.0,
                          ),
                        ),
                        child: ClipOval(
                          child: _buildHeaderProfileAvatar(isSuper),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_isLoading)
              const SliverToBoxAdapter(
                child: AdminDashboardSkeleton(),
              )
            else if (_errorMessage != null)
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 48),
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: AppColors.geistMedium(13).copyWith(color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.cyan,
                            foregroundColor: const Color(0xFF040A12),
                          ),
                          onPressed: _loadDashboardData,
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_data != null) ...[
              // 2. Minimalist 2x2 KPI Grid
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildCleanKpiCard(
                              title: 'Total Users',
                              value: '${_data!.kpi.totalUsers}',
                              numericValue: _data!.kpi.totalUsers.toDouble(),
                              subtitle: '${_data!.kpi.adminCount} staff · ${_data!.kpi.guestCount} guests',
                              icon: Icons.people_alt_outlined,
                              accentColor: AppColors.cyan,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildCleanKpiCard(
                              title: 'Revenue',
                              value: _formatCurrency(_data!.kpi.totalRevenue),
                              numericValue: _data!.kpi.totalRevenue,
                              isCurrency: true,
                              subtitle: 'Merch & tier passes',
                              icon: Icons.monetization_on_outlined,
                              accentColor: const Color(0xFF22C55E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: (_hasPerm('tier_management') || _hasPerm('orders'))
                                  ? () => _openApprovalsModal(isSuper)
                                  : null,
                              behavior: HitTestBehavior.opaque,
                              child: _buildCleanKpiCard(
                                title: 'Pending',
                                value: '${_data!.kpi.pendingApprovalsCount}',
                                numericValue: _data!.kpi.pendingApprovalsCount.toDouble(),
                                subtitle: '${_data!.kpi.pendingTiersCount} passes · ${_data!.kpi.pendingOrdersCount} orders',
                                icon: Icons.pending_actions_rounded,
                                accentColor: _data!.kpi.pendingApprovalsCount > 0
                                    ? const Color(0xFFF5C451)
                                    : const Color(0xFF7B91A8),
                                isInteractive: _hasPerm('tier_management') || _hasPerm('orders'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _switchToTabKey(_AdminTabKey.tracker),
                              behavior: HitTestBehavior.opaque,
                              child: _buildCleanKpiCard(
                                title: 'On Clock',
                                value: '${_data!.kpi.activeStaffCount}',
                                numericValue: _data!.kpi.activeStaffCount.toDouble(),
                                subtitle: _data!.kpi.activeStaffCount > 0
                                    ? 'Active duty now'
                                    : 'Off the clock',
                                icon: Icons.timer_outlined,
                                accentColor: _data!.kpi.activeStaffCount > 0
                                    ? AppColors.cyan
                                    : const Color(0xFF7B91A8),
                                isLivePulsing: _data!.kpi.activeStaffCount > 0,
                                isInteractive: _visibleTabKeys.contains(_AdminTabKey.tracker),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Priority Action Banner + Revenue & Signups Graphs
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    _data!.activeStaff.isEmpty ? 88 : 16,
                  ),
                  child: Column(
                    children: [
                      if (_data!.kpi.pendingApprovalsCount > 0 &&
                          (_hasPerm('tier_management') || _hasPerm('orders')))
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Material(
                              color: const Color(0xFF0A1929),
                              child: InkWell(
                                onTap: () => _openApprovalsModal(isSuper),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFF5C451).withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Container(
                                          width: 3,
                                          color: const Color(0xFFF5C451),
                                        ),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(13, 13, 14, 13),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        '${_data!.kpi.pendingApprovalsCount} ${_data!.kpi.pendingApprovalsCount == 1 ? 'item needs' : 'items need'} approval',
                                                        style: AppColors.soraBold(13).copyWith(
                                                          color: const Color(0xFFF4F7FA),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        'Passes & merch orders',
                                                        style: AppColors.geistMedium(11).copyWith(
                                                          color: const Color(0xFF7B91A8),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Icon(
                                                  Icons.chevron_right_rounded,
                                                  color: const Color(0xFFF5C451).withValues(alpha: 0.8),
                                                  size: 20,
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
                            ),
                          ),
                        ),

                      // Minimalist Revenue Trend & Signups Charts
                      AdminDashboardCharts(data: _data!),
                    ],
                  ),
                ),
              ),

              // 4. Active Staff on Duty (Shown only if staff is actively clocked in)
              if (_data!.activeStaff.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'On duty',
                              style: AppColors.soraBold(14).copyWith(
                                color: const Color(0xFFF4F7FA),
                              ),
                            ),
                            Text(
                              '${_data!.activeStaff.length} active',
                              style: AppColors.geistMedium(12).copyWith(
                                color: const Color(0xFF7B91A8),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Column(
                          children: _data!.activeStaff.map((staff) {
                            final isWorking = staff.isWorking;
                            final statusColor = isWorking ? const Color(0xFF22C55E) : const Color(0xFFF5C451);
                            final projColor = TimeTrackingProjectModel.parseColor(staff.projectColor);
                            final elapsed = _formatElapsed(staff.clockInEpoch);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A1929),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.06),
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 17,
                                    backgroundColor: const Color(0xFF051424),
                                    child: Text(
                                      staff.userName.isNotEmpty ? staff.userName[0].toUpperCase() : 'S',
                                      style: AppColors.soraBold(12).copyWith(color: const Color(0xFFF4F7FA)),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          staff.userName,
                                          style: AppColors.soraBold(13).copyWith(color: const Color(0xFFF4F7FA)),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(color: projColor, shape: BoxShape.circle),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                staff.projectName,
                                                style: AppColors.geistMedium(11).copyWith(color: const Color(0xFF7B91A8)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        elapsed,
                                        style: AppColors.soraBold(12).copyWith(color: const Color(0xFFF4F7FA)),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              color: statusColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            isWorking ? 'Working' : 'On break',
                                            style: AppColors.geistMedium(10).copyWith(color: const Color(0xFF7B91A8)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const SliverToBoxAdapter(
                  child: SizedBox(height: 90),
                ),
            ],
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // TAB 2: PENDING APPROVALS & ORDERS
  // =========================================================================
  Widget _buildApprovalsView(bool isSuper, StateSetter setModalState) {
    final pending = (_data?.recentPending ?? []).where((item) {
      if (item.type == 'tier_purchase' && !_hasPerm('tier_management')) return false;
      if (item.type == 'merch_order' && !_hasPerm('orders')) return false;
      return true;
    }).toList();
    final filtered = pending.where((item) {
      if (_approvalFilter == 'all') return true;
      return item.type == _approvalFilter;
    }).toList();

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.cyan,
        onRefresh: () async {
          await _loadDashboardData();
          if (mounted) setModalState(() {});
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Approvals',
                      style: AppColors.soraBold(20).copyWith(
                        color: const Color(0xFFF4F7FA),
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${filtered.length} ${filtered.length == 1 ? 'item' : 'items'} awaiting review',
                      style: AppColors.geistMedium(12).copyWith(color: const Color(0xFF7B91A8)),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF7B91A8), size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Filter chips (filtered by permissions)
            Row(
              children: [
                if (_hasPerm('tier_management') && _hasPerm('orders')) ...[
                  _buildApprovalFilterChip('All', 'all', setModalState),
                  const SizedBox(width: 8),
                ],
                if (_hasPerm('tier_management')) ...[
                  _buildApprovalFilterChip('Passes', 'tier_purchase', setModalState),
                  const SizedBox(width: 8),
                ],
                if (_hasPerm('orders')) _buildApprovalFilterChip('Orders', 'merch_order', setModalState),
              ],
            ),
            const SizedBox(height: 16),

            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1929),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, color: AppColors.cyan.withValues(alpha: 0.5), size: 36),
                      const SizedBox(height: 10),
                      Text(
                        'All caught up',
                        style: AppColors.soraBold(14).copyWith(color: const Color(0xFFF4F7FA)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'No pending items in this category.',
                        style: AppColors.geistMedium(12).copyWith(color: const Color(0xFF52657A)),
                      ),
                    ],
                  ),
                ),
              )
            else
              Column(
                children: filtered.map((item) {
                  final isPass = item.isTierPurchase;
                  final accent = isPass ? AppColors.cyan : const Color(0xFFF5C451);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1929),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(width: 3, color: accent),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(13, 14, 14, 14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            isPass ? 'Tier pass' : 'Merch order',
                                            style: AppColors.geistBold(11).copyWith(color: accent),
                                          ),
                                          const Spacer(),
                                          Text(
                                            _formatCurrency(item.amount),
                                            style: AppColors.soraBold(14).copyWith(color: const Color(0xFFF4F7FA)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.title,
                                        style: AppColors.soraBold(14).copyWith(color: const Color(0xFFF4F7FA)),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${item.userName} · ${item.userEmail}',
                                        style: AppColors.geistMedium(11).copyWith(color: const Color(0xFF7B91A8)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.paymentMethod,
                                        style: AppColors.geistMedium(11).copyWith(color: const Color(0xFF52657A)),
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
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildApprovalFilterChip(String label, String value, StateSetter setModalState) {
    final isSelected = _approvalFilter == value;
    return GestureDetector(
      onTap: () {
        if (mounted) setState(() => _approvalFilter = value);
        setModalState(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.cyan : const Color(0xFF0A1929),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? AppColors.cyan : Colors.white.withValues(alpha: 0.1)),
        ),
        child: Text(
          label,
          style: AppColors.geistBold(11).copyWith(
            color: isSelected ? const Color(0xFF040A12) : Colors.white70,
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // MINIMALIST 2X2 KPI CARD (FLAT MATTE, QUIET BORDERS, ZERO GLOW)
  // =========================================================================
  Widget _buildCleanKpiCard({
    required String title,
    required String value,
    double? numericValue,
    bool isCurrency = false,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    bool isLivePulsing = false,
    bool isInteractive = false,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, anim, _) {
        final displayValue = numericValue != null
            ? (isCurrency
                ? _formatCurrency(numericValue * anim)
                : '${(numericValue * anim).round()}')
            : value;

        return Opacity(
          opacity: anim.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - anim)),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1929),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                  width: 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        title,
                        style: AppColors.geistMedium(12).copyWith(
                          color: const Color(0xFF7B91A8),
                        ),
                      ),
                      if (isLivePulsing)
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: accentColor,
                            shape: BoxShape.circle,
                          ),
                        )
                      else if (isInteractive)
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: Colors.white.withValues(alpha: 0.28),
                        )
                      else
                        Icon(
                          icon,
                          size: 15,
                          color: const Color(0xFF52657A),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    displayValue,
                    style: GoogleFonts.sora(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFF4F7FA),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppColors.geistMedium(11).copyWith(
                      color: const Color(0xFF52657A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderProfileAvatar(bool isSuper) {
    final avatarUrl = _currentUser?.resolvedAvatarUrl ?? _data?.user.avatarUrl;
    final name = _currentUser?.name ?? _data?.user.name ?? 'Admin';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'A';
    final accentColor = isSuper ? const Color(0xFFF59E0B) : AppColors.cyan;

    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      return Image.network(
        avatarUrl,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildAvatarInitial(initial, accentColor),
      );
    }
    return _buildAvatarInitial(initial, accentColor);
  }

  Widget _buildAvatarInitial(String initial, Color accentColor) {
    return Container(
      color: const Color(0xFF0D172A),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: AppColors.soraBold(16).copyWith(color: accentColor),
      ),
    );
  }
}
