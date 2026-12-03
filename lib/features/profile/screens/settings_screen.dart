import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/user_model.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/features/chat/services/chat_service.dart';
import 'package:dream_community_app/features/profile/screens/edit_profile_screen.dart';
import 'package:dream_community_app/features/admin/screens/admin_dashboard_screen.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class SettingsScreen extends StatefulWidget {
  final UserModel user;

  const SettingsScreen({super.key, required this.user});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadNotificationPref();
  }

  Future<void> _loadNotificationPref() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true);
    }
  }

  Future<void> _toggleNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);
    if (mounted) setState(() => _notificationsEnabled = value);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final initial = u.initials;
    final hasAvatar = u.resolvedAvatarUrl != null && u.resolvedAvatarUrl!.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Settings', style: AppColors.soraBold(16)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        children: [
          // ── PROFILE CARD ──
          _settingsCard(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                onTap: () async {
                  final result = await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => EditProfileScreen(user: widget.user),
                  ));
                  if (result == true && mounted) Navigator.pop(context, true);
                },
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: hasAvatar
                    ? ClipOval(
                        child: Image.network(
                          u.resolvedAvatarUrl!,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.background),
                            child: Center(child: Text(initial, style: AppColors.soraBold(20))),
                          ),
                        ),
                      )
                    : Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.background,
                        ),
                        child: Center(child: Text(initial, style: AppColors.soraBold(20))),
                      ),
                title: Text(u.name, style: AppColors.soraBold(14)),
                subtitle: Text('@${u.username ?? u.name.replaceAll(' ', '').toLowerCase()}', style: AppColors.geistMedium(12).copyWith(color: AppColors.textMuted)),
                trailing: Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ── NOTIFICATIONS ──
          _settingsCard(
            child: Material(
              color: Colors.transparent,
              child: _toggleTile(
                icon: Icons.notifications_outlined,
                title: 'Notifications',
                value: _notificationsEnabled,
                onChanged: _toggleNotifications,
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ── ADMIN CONSOLE (Admins only) ──
          if (widget.user.isAdmin) ...[
            _settingsCard(
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  onTap: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                      (route) => false,
                    );
                  },
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: const Icon(Icons.shield_rounded, color: AppColors.cyan, size: 22),
                  title: Text(
                    'Admin Dashboard',
                    style: AppColors.soraBold(14).copyWith(color: AppColors.cyan),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.cyan, size: 20),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          const SizedBox(height: 16),

          // ── BLOCKED USERS ──
          _settingsCard(
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                onTap: _showBlockedUsersModal,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const Icon(Icons.block_rounded, color: AppColors.textMuted, size: 20),
                title: Text('Blocked Users', style: AppColors.geistMedium(14)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ── LOGOUT BUTTON ──
          GestureDetector(
            onTap: () async {
              await AuthService().logout();
              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
              }
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.logout, color: AppColors.error, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Log Out',
                    style: AppColors.geistBold(14).copyWith(color: AppColors.error),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // ── DELETE ACCOUNT (Apple Guideline 5.1.1(v)) ──
          GestureDetector(
            onTap: _showDeleteAccountDialog,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 15),
              decoration: BoxDecoration(
                color: const Color(0xFF2A0F14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.delete_forever_rounded, color: AppColors.error, size: 19),
                  const SizedBox(width: 8),
                  Text(
                    'Delete Account',
                    style: AppColors.geistBold(14).copyWith(color: AppColors.error),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Future<void> _showBlockedUsersModal() async {
    final chatService = ChatService();
    List<Map<String, dynamic>> blocked = await chatService.getBlockedUsers();
    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0A1929),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Blocked Users', style: AppColors.soraBold(16)),
                    const SizedBox(height: 14),
                    if (blocked.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'You have not blocked any users.',
                            style: AppColors.geistRegular(13).copyWith(color: AppColors.textMuted),
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: blocked.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final item = blocked[idx];
                            final name = (item['name'] ?? 'User').toString();
                            final userId = item['id'];
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D1F33),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: AppColors.cyan.withValues(alpha: 0.15),
                                    child: Text(
                                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                                      style: AppColors.soraBold(12).copyWith(color: AppColors.cyan),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: AppColors.geistMedium(13).copyWith(color: Colors.white),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      final ok = await chatService.unblockUser(userId);
                                      if (ok) {
                                        setModalState(() {
                                          blocked = blocked.where((b) => b['id'] != userId).toList();
                                        });
                                        if (mounted) {
                                          AppToast.show(context, '$name unblocked.', type: ToastType.success);
                                        }
                                      }
                                    },
                                    child: Text(
                                      'Unblock',
                                      style: AppColors.geistBold(12).copyWith(color: AppColors.cyan),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showDeleteAccountDialog() async {
    final passwordController = TextEditingController();
    bool obscure = true;
    bool isDeleting = false;
    String? errorMsg;

    await showDialog(
      context: context,
      barrierDismissible: !isDeleting,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF0A1929),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.35)),
              ),
              title: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Delete Account',
                      style: AppColors.soraBold(16).copyWith(color: Colors.white),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This will permanently delete your account, journal entries, and profile data. This action cannot be undone.',
                    style: AppColors.geistRegular(12).copyWith(color: Colors.white70, height: 1.45),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    obscureText: obscure,
                    enabled: !isDeleting,
                    style: AppColors.geistRegular(13).copyWith(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Enter your password to confirm',
                      hintStyle: AppColors.geistRegular(12).copyWith(color: Colors.white38),
                      filled: true,
                      fillColor: const Color(0xFF051424),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.error),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: Colors.white54,
                          size: 18,
                        ),
                        onPressed: () => setDialogState(() => obscure = !obscure),
                      ),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: AppColors.geistMedium(11).copyWith(color: AppColors.error),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                  child: Text('Cancel', style: AppColors.geistMedium(13).copyWith(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: isDeleting
                      ? null
                      : () async {
                          final pwd = passwordController.text.trim();
                          if (pwd.isEmpty) {
                            setDialogState(() => errorMsg = 'Please enter your password.');
                            return;
                          }
                          setDialogState(() {
                            isDeleting = true;
                            errorMsg = null;
                          });
                          final err = await AuthService().deleteAccount(password: pwd);
                          if (err == null) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              AppToast.show(context, 'Your account has been deleted.', type: ToastType.info);
                              Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
                            }
                          } else {
                            setDialogState(() {
                              isDeleting = false;
                              errorMsg = err;
                            });
                          }
                        },
                  child: isDeleting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text('Delete Forever', style: AppColors.geistBold(12).copyWith(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
    passwordController.dispose();
  }

  Widget _settingsCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }

  Widget _divider() {
    return Container(height: 1, color: Colors.white.withOpacity(0.05));
  }

  Widget _toggleTile({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textMuted, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: AppColors.geistMedium(14).copyWith(color: AppColors.textPrimary),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.cyan,
            activeTrackColor: AppColors.cyan.withOpacity(0.3),
            inactiveThumbColor: AppColors.textMuted,
            inactiveTrackColor: Colors.white.withOpacity(0.1),
          ),
        ],
      ),
    );
  }

  Widget _navTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textMuted, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: AppColors.geistMedium(14).copyWith(color: AppColors.textPrimary),
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
          ],
        ),
      ),
    );
  }
}
