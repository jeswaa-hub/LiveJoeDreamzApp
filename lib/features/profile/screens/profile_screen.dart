import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/user_model.dart';
import 'package:dream_community_app/core/widgets/dream_toast.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/features/profile/screens/settings_screen.dart';
import 'package:dream_community_app/features/profile/screens/edit_profile_screen.dart';
import 'package:dream_community_app/features/admin/widgets/admin_user_roles_sheet.dart';
import 'package:dream_community_app/features/community_tier/screens/community_tier_screen.dart';
import 'package:dream_community_app/features/profile/widgets/change_password_modal.dart';
import 'package:dream_community_app/core/services/pending_approval_sync_service.dart';
import 'package:dream_community_app/shared/widgets/skeleton.dart';

class ProfileScreen extends StatefulWidget {
  final bool showBackButton;

  const ProfileScreen({super.key, this.showBackButton = false});

  @override
  State<ProfileScreen> createState() => ProfileScreenState();
}

class ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  UserModel? _user;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _loadUser();

    PendingApprovalSyncService.instance.onUserDataUpdated.addListener(_loadUser);
    PendingApprovalSyncService.instance.onAccessUnlocked.addListener(_loadUser);
  }

  @override
  void dispose() {
    PendingApprovalSyncService.instance.onUserDataUpdated.removeListener(_loadUser);
    PendingApprovalSyncService.instance.onAccessUnlocked.removeListener(_loadUser);
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    await _loadUser();
  }

  Future<void> _loadUser() async {
    final user = await AuthService().getCurrentUser();
    if (mounted) {
      setState(() {
        _user = user;
        _isLoading = false;
      });
    }
  }

  Future<void> _onRefresh() async {
    await _loadUser();
  }

  Future<void> _navigateToSettings() async {
    if (_user == null) await _loadUser();
    if (!mounted || _user == null) return;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SettingsScreen(user: _user!)),
    );
    if (result == true && mounted) {
      _loadUser();
    }
  }

  void _showChangePasswordModal() {
    ChangePasswordModal.show(context);
  }

  void _navigateToTierUpgrade() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CommunityTierScreen()),
    );
  }

  void _showLogoutConfirmation() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1527),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: const Color(0x24FFFFFF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.error.withOpacity(0.12),
                border: Border.all(color: AppColors.error.withOpacity(0.3)),
              ),
              child: const Icon(Icons.logout_rounded, color: AppColors.error, size: 26),
            ),
            const SizedBox(height: 16),
            Text('Log Out?', style: AppColors.soraBold(18)),
            const SizedBox(height: 8),
            Text(
              'Are you sure you want to sign out of your D.R.E.A.M. Community account?',
              textAlign: TextAlign.center,
              style: AppColors.geistMedium(13).copyWith(color: AppColors.textMuted, height: 1.5),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0x14FFFFFF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x1AFFFFFF)),
                      ),
                      alignment: Alignment.center,
                      child: Text('Cancel', style: AppColors.geistBold(14).copyWith(color: AppColors.textSecondary)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      Navigator.pop(ctx);
                      await AuthService().logout();
                      if (mounted) {
                        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.error.withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text('Log Out', style: AppColors.geistBold(14).copyWith(color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSkeleton() {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      child: Column(
        children: [
          // Top bar skeleton
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SkeletonBox(width: 96, height: 22, borderRadius: 6),
              Row(
                children: [
                  SkeletonBox(width: 38, height: 38, borderRadius: 12),
                  SizedBox(width: 8),
                  SkeletonBox(width: 38, height: 38, borderRadius: 12),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Centered Avatar & Identity Skeleton
          const SkeletonBox(width: 88, height: 88, borderRadius: 44),
          const SizedBox(height: 14),
          const SkeletonBox(width: 160, height: 18, borderRadius: 6),
          const SizedBox(height: 8),
          const SkeletonBox(width: 110, height: 22, borderRadius: 12),
          const SizedBox(height: 24),

          // 2-Column Metrics Bento Skeleton
          const Row(
            children: [
              Expanded(
                child: SkeletonBox(width: double.infinity, height: 84, borderRadius: 14),
              ),
              SizedBox(width: 12),
              Expanded(
                child: SkeletonBox(width: double.infinity, height: 84, borderRadius: 14),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Account Info Card Skeleton
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 120, height: 13, borderRadius: 4),
                SizedBox(height: 16),
                SkeletonBox(width: double.infinity, height: 16, borderRadius: 4),
                SizedBox(height: 14),
                SkeletonBox(width: double.infinity, height: 16, borderRadius: 4),
                SizedBox(height: 14),
                SkeletonBox(width: 210, height: 16, borderRadius: 4),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Bio Card Skeleton
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 80, height: 13, borderRadius: 4),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 12, borderRadius: 4),
                SizedBox(height: 8),
                SkeletonBox(width: 190, height: 12, borderRadius: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAdmin = _user?.isAdmin == true;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _isLoading
            ? _buildProfileSkeleton()
            : RefreshIndicator(
                onRefresh: _onRefresh,
                color: AppColors.cyan,
                backgroundColor: AppColors.surface,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: isAdmin
                      ? _buildAdminProfileContent()
                      : Column(
                          children: [
                            _buildTopBar(),
                            const SizedBox(height: 12),
                            _buildHeroIdentity(),
                            const SizedBox(height: 20),
                            _buildMetricsBento(),
                            const SizedBox(height: 20),
                            _buildAccountCredentialsBento(),
                            const SizedBox(height: 20),
                            _buildBioBento(),
                            const SizedBox(height: 24),
                            _buildLogout(),
                            const SizedBox(height: 110), // Bottom nav safe padding
                          ],
                        ),
                ),
              ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // EXECUTIVE ADMIN & SUPER ADMIN PROFILE CONTENT
  // ─────────────────────────────────────────────────────────────
  Widget _buildAdminProfileContent() {
    final isSuper = _user?.isSuperAdmin ?? false;
    final roleColor = isSuper ? const Color(0xFFF59E0B) : AppColors.cyan;

    return Column(
      children: [
        _buildAdminTopBar(isSuper),
        const SizedBox(height: 14),
        _buildAdminHeroIdentity(isSuper, roleColor),
        const SizedBox(height: 18),
        _buildAdminAuthorityBento(isSuper, roleColor),
        const SizedBox(height: 18),
        _buildAdminToolsBento(isSuper, roleColor),
        const SizedBox(height: 18),
        _buildAccountCredentialsBento(),
        const SizedBox(height: 18),
        _buildBioBento(),
        const SizedBox(height: 24),
        _buildLogout(),
        const SizedBox(height: 110),
      ],
    );
  }

  Widget _buildAdminTopBar(bool isSuper) {
    final roleColor = isSuper ? const Color(0xFFF59E0B) : AppColors.cyan;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          if (widget.showBackButton || Navigator.canPop(context)) ...[
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                margin: const EdgeInsets.only(right: 14),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D1527),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0x22FFFFFF)),
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
              ),
            ),
          ],
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'Profile',
                    style: AppColors.soraBold(20),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: roleColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: roleColor.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    isSuper ? 'SUPER ADMIN' : 'ADMIN',
                    style: AppColors.geistBold(9).copyWith(color: roleColor, letterSpacing: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _navigateToSettings,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF0D1527),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x22FFFFFF)),
              ),
              child: const Icon(Icons.settings_outlined, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminHeroIdentity(bool isSuper, Color roleColor) {
    final name = _user?.name ?? 'Admin';
    final rawUsername = _user?.username;
    final username = (rawUsername != null && rawUsername.isNotEmpty)
        ? '@$rawUsername'
        : '@${name.replaceAll(' ', '').toLowerCase()}';
    final email = _user?.email ?? '';
    final initial = _user?.initials ?? 'A';
    final hasAvatar = _user?.resolvedAvatarUrl != null && _user!.resolvedAvatarUrl!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F1A30), Color(0xFF081120)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: roleColor.withValues(alpha: 0.3), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: roleColor.withValues(alpha: 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            // Executive Avatar Ring
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                final v = _pulseController.value;
                return Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: roleColor.withValues(alpha: 0.6 + v * 0.4),
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: roleColor.withValues(alpha: 0.2 + v * 0.2),
                        blurRadius: 16 + v * 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(4),
                  child: ClipOval(
                    child: hasAvatar
                        ? Image.network(
                            _user!.resolvedAvatarUrl!,
                            width: 84,
                            height: 84,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _buildAvatarFallback(initial),
                          )
                        : _buildAvatarFallback(initial),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),

            // User Name
            Text(
              name,
              textAlign: TextAlign.center,
              style: AppColors.soraBold(20).copyWith(letterSpacing: -0.2),
            ),
            const SizedBox(height: 4),

            // User Handle & Email Pill
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    username,
                    style: AppColors.geistBold(13).copyWith(color: roleColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 3,
                  height: 3,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x44FFFFFF),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: GestureDetector(
                    onTap: () {
                      if (email.isNotEmpty) {
                        Clipboard.setData(ClipboardData(text: email));
                        DreamToast.success(context, 'Email copied to clipboard!');
                      }
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            email,
                            style: AppColors.geistMedium(12).copyWith(color: AppColors.textMuted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.copy_rounded, color: AppColors.textMuted.withValues(alpha: 0.5), size: 12),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Official Authority Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: roleColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: roleColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSuper ? Icons.admin_panel_settings_rounded : Icons.shield_rounded,
                    color: roleColor,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isSuper ? 'FULL ACCESS' : 'TEAM ACCESS',
                    style: AppColors.geistBold(10).copyWith(
                      color: roleColor,
                      letterSpacing: 0.8,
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

  Widget _buildAdminAuthorityBento(bool isSuper, Color roleColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1527),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0x1FFFFFFF)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            _adminInfoColumn('ROLE', isSuper ? 'Super Admin' : 'Admin', valueColor: AppColors.cyan),
            _verticalDivider(),
            _adminInfoColumn('ACCESS', isSuper ? 'Full Access' : 'Team Access'),
            _verticalDivider(),
            _adminInfoColumn('STATUS', 'Active', valueColor: const Color(0xFF22C55E)),
          ],
        ),
      ),
    );
  }

  Widget _adminInfoColumn(String label, String value, {Color valueColor = Colors.white}) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: AppColors.geistBold(10).copyWith(color: AppColors.textMuted, letterSpacing: 1.0),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppColors.soraBold(13).copyWith(color: valueColor),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminToolsBento(bool isSuper, Color roleColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MANAGE ACCOUNT',
            style: AppColors.geistBold(11).copyWith(
              color: AppColors.textMuted,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0D1527),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Column(
              children: [
                if (isSuper) ...[
                  _adminActionTile(
                    icon: Icons.admin_panel_settings_rounded,
                    iconColor: const Color(0xFFF59E0B),
                    title: 'Manage Staff & Roles',
                    onTap: () {
                      AdminUserRolesSheet.show(context, onRoleUpdated: _loadUser);
                    },
                  ),
                  _rowDivider(),
                ],
                _adminActionTile(
                  icon: Icons.edit_note_rounded,
                  iconColor: AppColors.cyan,
                  title: 'Edit Profile',
                  onTap: () async {
                    if (_user != null) {
                      final updated = await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => EditProfileScreen(user: _user!)),
                      );
                      if (updated == true) _loadUser();
                    }
                  },
                ),
                _rowDivider(),
                _adminActionTile(
                  icon: Icons.lock_reset_rounded,
                  iconColor: AppColors.cyan,
                  title: 'Change Password',
                  onTap: _showChangePasswordModal,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _adminActionTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: AppColors.soraBold(13).copyWith(color: Colors.white),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white30, size: 14),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 1. TOP APP BAR
  // ─────────────────────────────────────────────────────────────
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          if (widget.showBackButton || Navigator.canPop(context)) ...[
            GestureDetector(
              onTap: () => Navigator.pop(context),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.only(right: 12, top: 4, bottom: 4),
                child: Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFFF4F7FA), size: 18),
              ),
            ),
          ],
          Text(
            'Profile',
            style: AppColors.soraBold(22).copyWith(
              color: const Color(0xFFF4F7FA),
              letterSpacing: -0.2,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: _navigateToSettings,
            tooltip: 'Settings',
            splashRadius: 20,
            icon: const Icon(Icons.settings_outlined, color: Color(0xFF7B91A8), size: 21),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 2. OPEN MINIMALIST IDENTITY BLOCK
  // ─────────────────────────────────────────────────────────────
  Widget _buildHeroIdentity() {
    final name = _user?.name ?? 'Dreamer';
    final rawUsername = _user?.username;
    final username = (rawUsername != null && rawUsername.isNotEmpty)
        ? '@$rawUsername'
        : '@${name.replaceAll(' ', '').toLowerCase()}';
    final initial = _user?.initials ?? '?';
    final hasAvatar = _user?.resolvedAvatarUrl != null && _user!.resolvedAvatarUrl!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF0A1929),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1.0,
              ),
            ),
            child: ClipOval(
              child: hasAvatar
                  ? Image.network(
                      _user!.resolvedAvatarUrl!,
                      width: 78,
                      height: 78,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _buildAvatarFallback(initial),
                    )
                  : _buildAvatarFallback(initial),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: AppColors.soraBold(20).copyWith(
              color: const Color(0xFFF4F7FA),
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            username,
            style: AppColors.geistMedium(13).copyWith(color: const Color(0xFF7B91A8)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarFallback(String initial) {
    return Container(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF0A1929),
      ),
      child: Center(
        child: Text(
          initial,
          style: AppColors.soraBold(26).copyWith(color: AppColors.cyan),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 3. CLEAN 3-COLUMN SUMMARY STRIP
  // ─────────────────────────────────────────────────────────────
  Widget _buildMetricsBento() {
    final rawTier = (_user?.tier ?? 'free').toLowerCase().trim();
    final tierDisplay = (rawTier.isEmpty || rawTier == 'free' || rawTier == 'guest')
        ? 'Free'
        : rawTier[0].toUpperCase() + rawTier.substring(1);
    final role = _user?.role ?? 'guest';
    final roleDisplay = role.isEmpty ? 'Guest' : role[0].toUpperCase() + role.substring(1);
    final memberSince = _user?.createdAt != null
        ? _parseMemberSince(_user!.createdAt!)
        : 'N/A';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0A1929),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            _metricColumn('Role', roleDisplay),
            _verticalDivider(),
            _metricColumn('Package', tierDisplay, isAccent: true, onTap: _navigateToTierUpgrade),
            _verticalDivider(),
            _metricColumn('Joined', memberSince),
          ],
        ),
      ),
    );
  }

  Widget _metricColumn(
    String label,
    String value, {
    bool isAccent = false,
    VoidCallback? onTap,
  }) {
    final columnContent = Column(
      children: [
        Text(
          label,
          style: AppColors.geistMedium(11).copyWith(
            color: const Color(0xFF7B91A8),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppColors.soraBold(14).copyWith(
            color: isAccent ? AppColors.cyan : const Color(0xFFF4F7FA),
          ),
        ),
      ],
    );

    return Expanded(
      child: onTap != null
          ? GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: columnContent,
            )
          : columnContent,
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 30,
      color: Colors.white.withValues(alpha: 0.06),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 4. UNIFIED ACCOUNT CARD
  // ─────────────────────────────────────────────────────────────
  Widget _buildAccountCredentialsBento() {
    final rawUsername = _user?.username;
    final username = (rawUsername != null && rawUsername.isNotEmpty) ? '@$rawUsername' : 'Not set';
    final email = _user?.email ?? 'Not set';
    final phone = (_user?.phone != null && _user!.phone!.isNotEmpty) ? _user!.phone! : 'Not set';
    final location = (_user?.location != null && _user!.location!.isNotEmpty) ? _user!.location! : 'Not set';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Account',
            style: AppColors.geistMedium(12).copyWith(
              color: const Color(0xFF7B91A8),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Column(
              children: [
                _credentialRow(
                  icon: Icons.alternate_email_rounded,
                  label: 'Username',
                  value: username,
                  isPlaceholder: username == 'Not set',
                ),
                _rowDivider(),
                _credentialRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'Email',
                  value: email,
                  copyable: true,
                ),
                _rowDivider(),
                _credentialRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: phone,
                  isPlaceholder: phone == 'Not set',
                ),
                _rowDivider(),
                _credentialRow(
                  icon: Icons.location_on_outlined,
                  label: 'Location',
                  value: location,
                  isPlaceholder: location == 'Not set',
                ),
                _rowDivider(),
                _credentialRow(
                  icon: Icons.lock_outline_rounded,
                  label: 'Password',
                  value: '••••••••••••',
                  trailing: Text(
                    'Change',
                    style: AppColors.geistBold(12).copyWith(color: AppColors.cyan),
                  ),
                  onTap: _showChangePasswordModal,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _credentialRow({
    required IconData icon,
    required String label,
    required String value,
    bool copyable = false,
    bool isPlaceholder = false,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap ??
          (copyable && value.isNotEmpty && value != 'Not set'
              ? () {
                  Clipboard.setData(ClipboardData(text: value));
                  DreamToast.success(context, '$label copied');
                }
              : null),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.cyan, size: 19),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppColors.geistMedium(11).copyWith(color: const Color(0xFF7B91A8)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: AppColors.geistMedium(14).copyWith(
                      color: isPlaceholder ? const Color(0xFF52657A) : const Color(0xFFF4F7FA),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailing != null)
              trailing
            else if (copyable && value != 'Not set')
              const Icon(Icons.copy_rounded, color: Color(0xFF7B91A8), size: 16),
          ],
        ),
      ),
    );
  }

  Widget _rowDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: Colors.white.withValues(alpha: 0.05),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 5. BIO (SHOWN ONLY WHEN SET — ZERO CLUTTER)
  // ─────────────────────────────────────────────────────────────
  Widget _buildBioBento() {
    final bio = _user?.bio;
    final hasBio = bio != null && bio.trim().isNotEmpty;
    if (!hasBio) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bio',
            style: AppColors.geistMedium(12).copyWith(
              color: const Color(0xFF7B91A8),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Text(
              bio,
              style: AppColors.geistMedium(13).copyWith(
                color: const Color(0xFFCBD5E1),
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // 6. QUIET LOG OUT ACTION
  // ─────────────────────────────────────────────────────────────
  Widget _buildLogout() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _showLogoutConfirmation,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.logout_rounded, color: Color(0xFFF87171), size: 18),
              const SizedBox(width: 8),
              Text(
                'Log Out',
                style: AppColors.geistBold(14).copyWith(
                  color: const Color(0xFFF87171),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _parseMemberSince(dynamic dateInput) {
    DateTime? date;
    if (dateInput is int) {
      date = dateInput > 10000000000
          ? DateTime.fromMillisecondsSinceEpoch(dateInput)
          : DateTime.fromMillisecondsSinceEpoch(dateInput * 1000);
    } else if (dateInput is String) {
      final raw = dateInput.endsWith('Z') ? dateInput : '${dateInput}Z';
      date = DateTime.tryParse(raw)?.toLocal();
    }
    if (date == null) return dateInput?.toString() ?? 'N/A';
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.year}';
  }
}
