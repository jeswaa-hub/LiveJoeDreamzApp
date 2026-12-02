import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dream_community_app/core/models/admin_dashboard_model.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/features/admin/services/admin_service.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class AdminUserRolesSheet extends StatefulWidget {
  final VoidCallback onRoleUpdated;
  final bool embedded;

  const AdminUserRolesSheet({
    super.key,
    required this.onRoleUpdated,
    this.embedded = false,
  });

  static void show(BuildContext context, {required VoidCallback onRoleUpdated}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AdminUserRolesSheet(onRoleUpdated: onRoleUpdated),
    );
  }

  @override
  State<AdminUserRolesSheet> createState() => _AdminUserRolesSheetState();
}

class _AdminUserRolesSheetState extends State<AdminUserRolesSheet> {
  final AdminService _adminService = AdminService();
  final TextEditingController _searchController = TextEditingController();

  int _tabIndex = 0; // 0 = Users, 1 = Roles & Access

  List<dynamic> _users = [];
  bool _isLoadingUsers = true;
  String _roleFilter = 'all';
  int _currentPage = 1;
  int _lastPage = 1;
  int _totalUsers = 0;
  bool _isUpdating = false;

  List<AdminRoleModel> _roles = [];
  List<PermissionGroupModel> _permissionGroups = [];
  bool _isLoadingRoles = true;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
    _fetchRoles();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchUsers({int page = 1}) async {
    setState(() => _isLoadingUsers = true);
    final res = await _adminService.getUsers(
      search: _searchController.text,
      role: _roleFilter,
      page: page,
      perPage: 10,
      staffOnly: true,
    );

    if (!mounted) return;
    if (res != null && res['data'] != null) {
      setState(() {
        _users = res['data'] as List<dynamic>;
        _currentPage = res['current_page'] ?? 1;
        _lastPage = res['last_page'] ?? 1;
        _totalUsers = (res['total'] as num?)?.toInt() ?? _users.length;
        _isLoadingUsers = false;
      });
    } else {
      setState(() => _isLoadingUsers = false);
    }
  }

  Future<void> _fetchRoles() async {
    setState(() => _isLoadingRoles = true);
    final res = await _adminService.getRoles();
    if (!mounted) return;
    setState(() {
      _isLoadingRoles = false;
      if (res != null) {
        _roles = (res['roles'] as List<AdminRoleModel>?) ?? [];
        _permissionGroups = (res['permissionGroups'] as List<PermissionGroupModel>?) ?? [];
      }
    });
  }

  void _showRoleChangeDialog(dynamic user) {
    final currentRole = (user['role'] ?? 'guest').toString();
    final currentAdminRoleId = (user['admin_role_id'] as num?)?.toInt();
    String selectedRole = currentRole;
    int? selectedAdminRoleId = currentAdminRoleId;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0D172A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppColors.cyan.withValues(alpha: 0.3), width: 1.2),
          ),
          title: Row(
            children: [
              const Icon(Icons.security_rounded, color: AppColors.cyan, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Role & Access',
                  style: AppColors.soraBold(17).copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Assign authorization level for:',
                  style: AppColors.geistMedium(12).copyWith(color: Colors.white.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 4),
                Text(
                  user['name'] ?? user['email'] ?? 'User',
                  style: AppColors.soraBold(14).copyWith(color: AppColors.cyan),
                ),
                Text(
                  user['email'] ?? '',
                  style: AppColors.geistRegular(11).copyWith(color: Colors.white.withValues(alpha: 0.4)),
                ),
                const SizedBox(height: 16),
                _buildRoleOption(
                  title: 'Super Admin',
                  subtitle: 'Full master access across mobile & website',
                  value: 'super_admin',
                  groupValue: selectedRole,
                  color: const Color(0xFFF59E0B),
                  onSelect: (val) => setDialogState(() {
                    selectedRole = val;
                    selectedAdminRoleId = null;
                  }),
                ),
                const SizedBox(height: 8),
                _buildRoleOption(
                  title: 'Admin',
                  subtitle: 'Access controlled by assigned Admin Role',
                  value: 'admin',
                  color: AppColors.cyan,
                  groupValue: selectedRole,
                  onSelect: (val) => setDialogState(() => selectedRole = val),
                ),
                if (selectedRole == 'admin') ...[
                  const SizedBox(height: 12),
                  Text(
                    'ASSIGN ACCESS PROFILE',
                    style: AppColors.geistBold(10).copyWith(color: AppColors.cyan, letterSpacing: 1.0),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      GestureDetector(
                        onTap: () => setDialogState(() => selectedAdminRoleId = null),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: selectedAdminRoleId == null ? AppColors.cyan : const Color(0xFF060B14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selectedAdminRoleId == null
                                  ? AppColors.cyan
                                  : Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Text(
                            'Default Admin',
                            style: AppColors.geistBold(10).copyWith(
                              color: selectedAdminRoleId == null ? const Color(0xFF040A12) : Colors.white70,
                            ),
                          ),
                        ),
                      ),
                      ..._roles.map((r) {
                        final isPicked = selectedAdminRoleId == r.id;
                        return GestureDetector(
                          onTap: () => setDialogState(() => selectedAdminRoleId = r.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isPicked ? AppColors.cyan : const Color(0xFF060B14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isPicked ? AppColors.cyan : Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Text(
                              r.name,
                              style: AppColors.geistBold(10).copyWith(
                                color: isPicked ? const Color(0xFF040A12) : Colors.white70,
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                _buildRoleOption(
                  title: 'Guest / Member',
                  subtitle: 'Standard community & journal access',
                  value: 'guest',
                  color: Colors.white70,
                  groupValue: selectedRole,
                  onSelect: (val) => setDialogState(() {
                    selectedRole = val;
                    selectedAdminRoleId = null;
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Cancel', style: AppColors.geistMedium(13).copyWith(color: AppColors.textMuted)),
            ),
            GestureDetector(
              onTap: _isUpdating
                  ? null
                  : () async {
                      final unchanged = selectedRole == currentRole &&
                          (selectedRole != 'admin' || selectedAdminRoleId == currentAdminRoleId);
                      if (unchanged) {
                        Navigator.pop(dialogCtx);
                        return;
                      }
                      Navigator.pop(dialogCtx);
                      setState(() => _isUpdating = true);

                      final result = await _adminService.updateUserRole(
                        userId: user['id'],
                        role: selectedRole,
                        adminRoleId: selectedRole == 'admin' ? selectedAdminRoleId : null,
                        includeAdminRoleId: true,
                      );

                      if (mounted) {
                        setState(() => _isUpdating = false);
                        if (result['success'] == true) {
                          AppToast.show(context, result['message'], type: ToastType.success);
                          widget.onRoleUpdated();
                          _fetchUsers(page: _currentPage);
                          _fetchRoles();
                        } else {
                          AppToast.show(context, result['message'], type: ToastType.error);
                        }
                      }
                    },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.cyan,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.cyan.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  'Confirm Update',
                  style: AppColors.soraBold(12).copyWith(color: const Color(0xFF040A12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openRoleEditorSheet({AdminRoleModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final perms = Map<String, bool>.from(existing?.permissions ?? {'dashboard': true});
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
          final maxH = MediaQuery.of(sheetCtx).size.height * 0.9;
          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: Container(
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                      child: Row(
                        children: [
                          const Icon(Icons.tune_rounded, color: AppColors.cyan, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              existing == null ? 'NEW ACCESS ROLE' : 'EDIT ROLE PERMISSIONS',
                              style: AppColors.soraBold(14).copyWith(color: Colors.white, letterSpacing: 0.5),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white60),
                            onPressed: () => Navigator.pop(sheetCtx),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: Color(0x14FFFFFF), height: 1),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ROLE NAME',
                              style: AppColors.geistBold(10).copyWith(color: AppColors.cyan, letterSpacing: 1.0),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF040A12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                              ),
                              child: TextField(
                                controller: nameCtrl,
                                style: AppColors.geistMedium(13).copyWith(color: Colors.white),
                                onTapOutside: (_) => FocusScope.of(sheetCtx).unfocus(),
                                decoration: InputDecoration(
                                  hintText: 'e.g. Merch & Orders Staff',
                                  hintStyle: AppColors.geistRegular(12).copyWith(color: Colors.white30),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'DESCRIPTION (OPTIONAL)',
                              style: AppColors.geistBold(10).copyWith(color: Colors.white54, letterSpacing: 1.0),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF040A12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                              ),
                              child: TextField(
                                controller: descCtrl,
                                style: AppColors.geistRegular(12).copyWith(color: Colors.white),
                                onTapOutside: (_) => FocusScope.of(sheetCtx).unfocus(),
                                decoration: InputDecoration(
                                  hintText: 'Short summary of accessible pages...',
                                  hintStyle: AppColors.geistRegular(11).copyWith(color: Colors.white30),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ..._permissionGroups.map((group) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6, bottom: 8),
                                    child: Text(
                                      group.title.toUpperCase(),
                                      style: AppColors.geistBold(10).copyWith(
                                        color: group.title.contains('Mobile')
                                            ? AppColors.cyan
                                            : const Color(0xFFF59E0B),
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ),
                                  ...group.items.entries.map((entry) {
                                    final enabled = perms[entry.key] == true;
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0A1929),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: enabled
                                              ? AppColors.cyan.withValues(alpha: 0.35)
                                              : Colors.white.withValues(alpha: 0.06),
                                        ),
                                      ),
                                      child: SwitchListTile.adaptive(
                                        dense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                                        title: Text(
                                          entry.value,
                                          style: AppColors.geistMedium(12).copyWith(
                                            color: enabled ? Colors.white : Colors.white60,
                                          ),
                                        ),
                                        value: enabled,
                                        activeTrackColor: AppColors.cyan,
                                        onChanged: (v) => setSheet(() => perms[entry.key] = v),
                                      ),
                                    );
                                  }),
                                  const SizedBox(height: 8),
                                ],
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    const Divider(color: Color(0x14FFFFFF), height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                      child: GestureDetector(
                        onTap: saving
                            ? null
                            : () async {
                                if (nameCtrl.text.trim().isEmpty) {
                                  AppToast.show(context, 'Please enter a role name.', type: ToastType.error);
                                  return;
                                }
                                setSheet(() => saving = true);
                                final res = await _adminService.saveRole(
                                  id: existing?.id,
                                  name: nameCtrl.text,
                                  description: descCtrl.text,
                                  permissions: perms,
                                );
                                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                                if (!mounted) return;
                                if (res['success'] == true) {
                                  AppToast.show(context, res['message'] ?? 'Role saved.', type: ToastType.success);
                                  _fetchRoles();
                                  _fetchUsers(page: _currentPage);
                                  widget.onRoleUpdated();
                                } else {
                                  AppToast.show(context, res['message'] ?? 'Failed to save role.', type: ToastType.error);
                                }
                              },
                        child: Container(
                          width: double.infinity,
                          height: 48,
                          decoration: BoxDecoration(
                            color: saving ? AppColors.cyan.withValues(alpha: 0.5) : AppColors.cyan,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF040A12)),
                                )
                              : Text(
                                  existing == null ? 'CREATE ROLE' : 'SAVE PERMISSIONS',
                                  style: AppColors.soraBold(12).copyWith(
                                    color: const Color(0xFF040A12),
                                    letterSpacing: 0.9,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 350), () {
        nameCtrl.dispose();
        descCtrl.dispose();
      });
    });
  }

  Future<void> _confirmDeleteRole(AdminRoleModel role) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0A1929),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Delete Role?', style: AppColors.soraBold(15).copyWith(color: Colors.white)),
        content: Text(
          'Delete "${role.name}"? Assigned admins will revert to default admin access.',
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
    final res = await _adminService.deleteRole(role.id);
    if (!mounted) return;
    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Role deleted.', type: ToastType.success);
      _fetchRoles();
      _fetchUsers(page: _currentPage);
      widget.onRoleUpdated();
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to delete role.', type: ToastType.error);
    }
  }

  Widget _buildRoleOption({
    required String title,
    required String subtitle,
    required String value,
    required String groupValue,
    required Color color,
    required ValueChanged<String> onSelect,
  }) {
    final isSelected = value == groupValue;
    return GestureDetector(
      onTap: () => onSelect(value),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : const Color(0xFF060B14).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color.withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: isSelected ? color : Colors.white38, width: 2),
                color: isSelected ? color : Colors.transparent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppColors.soraBold(13).copyWith(color: isSelected ? color : Colors.white),
                  ),
                  Text(
                    subtitle,
                    style: AppColors.geistRegular(10).copyWith(color: Colors.white.withValues(alpha: 0.5)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;

    final body = Column(
      children: [
        if (!widget.embedded) ...[
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
        SizedBox(height: widget.embedded ? 14 : 12),

        // Simple Compact Header + Inline Mode Toggle
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'ROLES & ACCESS',
                  style: GoogleFonts.russoOne(
                    fontSize: 16,
                    letterSpacing: 1.0,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1929),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildCompactTab(0, 'Users'),
                    _buildCompactTab(1, 'Roles (${_roles.length})'),
                  ],
                ),
              ),
              if (!widget.embedded) ...[
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_tabIndex == 0)
          ..._buildUsersTab()
        else
          ..._buildRolesTab(),
      ],
    );

    if (widget.embedded) {
      return SafeArea(bottom: false, child: body);
    }

    return Container(
      height: screenH * 0.88,
      decoration: const BoxDecoration(
        color: Color(0xFF08121E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: body,
    );
  }

  Widget _buildCompactTab(int idx, String label) {
    final active = _tabIndex == idx;
    return GestureDetector(
      onTap: () => setState(() => _tabIndex = idx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.cyan : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: AppColors.geistBold(11).copyWith(
            color: active ? const Color(0xFF040A12) : Colors.white60,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildUsersTab() {
    final hasRoleFilter = _roleFilter != 'all';

    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF040A12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: TextField(
                  controller: _searchController,
                  style: AppColors.geistRegular(13).copyWith(color: Colors.white),
                  onSubmitted: (_) => _fetchUsers(page: 1),
                  decoration: InputDecoration(
                    hintText: 'Search by name, email, or username...',
                    hintStyle: AppColors.geistRegular(12).copyWith(color: Colors.white30),
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.cyan, size: 18),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, color: Colors.white38, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              _fetchUsers(page: 1);
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              color: const Color(0xFF0A1929),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: AppColors.cyan.withValues(alpha: 0.25)),
              ),
              offset: const Offset(0, 44),
              onSelected: (value) {
                if (_roleFilter != value) {
                  setState(() => _roleFilter = value);
                  _fetchUsers(page: 1);
                }
              },
              itemBuilder: (_) => [
                _buildFilterMenuItem('all', 'All Staff'),
                _buildFilterMenuItem('super_admin', 'Super Admin'),
                _buildFilterMenuItem('admin', 'Admin'),
              ],
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: hasRoleFilter
                      ? AppColors.cyan.withValues(alpha: 0.14)
                      : const Color(0xFF040A12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: hasRoleFilter
                        ? AppColors.cyan
                        : Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      color: hasRoleFilter ? AppColors.cyan : Colors.white70,
                      size: 19,
                    ),
                    if (hasRoleFilter)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.cyan,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: _isLoadingUsers
            ? const Center(child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.5))
            : _users.isEmpty
                ? Center(
                    child: Text(
                      'No staff accounts found.',
                      style: AppColors.geistMedium(13).copyWith(color: Colors.white54),
                    ),
                  )
                : RefreshIndicator(
                    color: AppColors.cyan,
                    onRefresh: () => _fetchUsers(page: _currentPage),
                    child: ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        2,
                        20,
                        widget.embedded ? 105 : 22,
                      ),
                      itemCount: _users.length + (_lastPage > 1 ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        if (index == _users.length) {
                          return _buildInlinePagination();
                        }

                        final user = _users[index];
                        final role = (user['role'] ?? 'guest').toString();
                        final customRoleName = user['admin_role']?['name']?.toString();
                        Color badgeColor = Colors.white54;
                        if (role == 'super_admin') badgeColor = const Color(0xFFF59E0B);
                        if (role == 'admin') badgeColor = AppColors.cyan;

                        return GestureDetector(
                          onTap: () => _showRoleChangeDialog(user),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A1929),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 15,
                                  backgroundColor: badgeColor.withValues(alpha: 0.14),
                                  child: Text(
                                    (user['name'] ?? 'U').toString().substring(0, 1).toUpperCase(),
                                    style: AppColors.soraBold(12).copyWith(color: badgeColor),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user['name'] ?? 'Unknown User',
                                        style: AppColors.soraBold(12).copyWith(color: Colors.white),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        role == 'admin' && customRoleName != null && customRoleName.isNotEmpty
                                            ? '${user['email'] ?? ''} • $customRoleName'
                                            : (user['email'] ?? ''),
                                        style: AppColors.geistRegular(10).copyWith(
                                          color: role == 'admin' && customRoleName != null && customRoleName.isNotEmpty
                                              ? AppColors.cyan
                                              : Colors.white.withValues(alpha: 0.45),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                                  ),
                                  child: Text(
                                    role == 'super_admin'
                                        ? 'SUPER'
                                        : role.toUpperCase(),
                                    style: AppColors.geistBold(9).copyWith(
                                      color: badgeColor,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    ];
  }

  Widget _buildInlinePagination() {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: _currentPage > 1 ? () => _fetchUsers(page: _currentPage - 1) : null,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: _currentPage > 1 ? AppColors.cyan : Colors.white24,
                  ),
                  Text(
                    'Prev',
                    style: AppColors.geistBold(11).copyWith(
                      color: _currentPage > 1 ? AppColors.cyan : Colors.white24,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            'Page $_currentPage / $_lastPage • $_totalUsers staff',
            style: AppColors.geistRegular(11).copyWith(color: Colors.white54),
          ),
          GestureDetector(
            onTap: _currentPage < _lastPage ? () => _fetchUsers(page: _currentPage + 1) : null,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Next',
                    style: AppColors.geistBold(11).copyWith(
                      color: _currentPage < _lastPage ? AppColors.cyan : Colors.white24,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: _currentPage < _lastPage ? AppColors.cyan : Colors.white24,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildRolesTab() {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Control which tabs & tools each Admin role sees',
                style: AppColors.geistRegular(11).copyWith(color: Colors.white54),
              ),
            ),
            GestureDetector(
              onTap: () => _openRoleEditorSheet(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.cyan,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_rounded, size: 15, color: Color(0xFF040A12)),
                    const SizedBox(width: 4),
                    Text('New Role', style: AppColors.soraBold(11).copyWith(color: const Color(0xFF040A12))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: _isLoadingRoles
            ? const Center(child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.5))
            : _roles.isEmpty
                ? Center(
                    child: Text(
                      'No custom admin roles yet.',
                      style: AppColors.geistMedium(13).copyWith(color: Colors.white54),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, widget.embedded ? 105 : 22),
                    itemCount: _roles.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final r = _roles[idx];
                      final enabledCount = r.permissions.values.where((v) => v).length;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1929),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.cyan.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.name, style: AppColors.soraBold(13).copyWith(color: Colors.white)),
                                  if (r.description.isNotEmpty)
                                    Text(
                                      r.description,
                                      style: AppColors.geistRegular(11).copyWith(color: Colors.white54),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$enabledCount permissions • ${r.usersCount} staff',
                                    style: AppColors.geistBold(10).copyWith(color: AppColors.cyan),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, color: AppColors.cyan, size: 19),
                              onPressed: () => _openRoleEditorSheet(existing: r),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 19),
                              onPressed: () => _confirmDeleteRole(r),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    ];
  }

  PopupMenuItem<String> _buildFilterMenuItem(String value, String label) {
    final selected = _roleFilter == value;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(
            selected ? Icons.check_rounded : Icons.circle_outlined,
            size: 16,
            color: selected ? AppColors.cyan : Colors.white38,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: AppColors.geistBold(12).copyWith(
              color: selected ? AppColors.cyan : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
