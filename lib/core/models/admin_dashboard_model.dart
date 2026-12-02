class AdminDashboardModel {
  final AdminUserModel user;
  final AdminKpiModel kpi;
  final AdminChartsModel charts;
  final List<AdminActiveStaffModel> activeStaff;
  final List<AdminPendingItemModel> recentPending;
  final List<AdminMemberItemModel> recentMembers;

  AdminDashboardModel({
    required this.user,
    required this.kpi,
    required this.charts,
    required this.activeStaff,
    required this.recentPending,
    required this.recentMembers,
  });

  factory AdminDashboardModel.fromJson(Map<String, dynamic> json) {
    return AdminDashboardModel(
      user: AdminUserModel.fromJson(json['user'] ?? {}),
      kpi: AdminKpiModel.fromJson(json['kpi'] ?? {}),
      charts: AdminChartsModel.fromJson(
        json['charts'] is Map ? Map<String, dynamic>.from(json['charts']) : const {},
      ),
      activeStaff: (json['active_staff'] as List? ?? [])
          .map((item) => AdminActiveStaffModel.fromJson(item as Map<String, dynamic>))
          .toList(),
      recentPending: (json['recent_pending'] as List? ?? [])
          .map((item) => AdminPendingItemModel.fromJson(item as Map<String, dynamic>))
          .toList(),
      recentMembers: (json['recent_members'] as List? ?? [])
          .map((item) => AdminMemberItemModel.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AdminUserModel {
  final dynamic id;
  final String name;
  final String email;
  final String role;
  final int? adminRoleId;
  final String? adminRoleName;
  final String? avatarUrl;
  final bool isSuperAdmin;
  final Map<String, bool> permissions;

  AdminUserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.adminRoleId,
    this.adminRoleName,
    this.avatarUrl,
    required this.isSuperAdmin,
    this.permissions = const {},
  });

  factory AdminUserModel.fromJson(Map<String, dynamic> json) {
    final role = (json['role'] ?? '').toString();
    final rawAvatar = json['avatar_url'] ?? json['avatarUrl'];
    final rawPerms = json['permissions'];
    return AdminUserModel(
      id: json['id'],
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      role: role,
      adminRoleId: (json['admin_role_id'] as num?)?.toInt(),
      adminRoleName: json['admin_role_name']?.toString(),
      avatarUrl: rawAvatar != null && rawAvatar.toString().isNotEmpty ? rawAvatar.toString() : null,
      isSuperAdmin: json['is_super_admin'] == true || role.toLowerCase() == 'super_admin',
      permissions: rawPerms is Map
          ? rawPerms.map((k, v) => MapEntry(k.toString(), v == true || v == 1))
          : const {},
    );
  }

  bool hasPermission(String key) {
    if (isSuperAdmin) return true;
    return permissions[key] == true;
  }

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'A';
  }
}

class AdminKpiModel {
  final int totalUsers;
  final int adminCount;
  final int guestCount;
  final double totalRevenue;
  final double merchRevenue;
  final double tierRevenue;
  final int pendingApprovalsCount;
  final int pendingTiersCount;
  final int pendingOrdersCount;
  final int activeStaffCount;

  AdminKpiModel({
    required this.totalUsers,
    required this.adminCount,
    required this.guestCount,
    required this.totalRevenue,
    required this.merchRevenue,
    required this.tierRevenue,
    required this.pendingApprovalsCount,
    required this.pendingTiersCount,
    required this.pendingOrdersCount,
    required this.activeStaffCount,
  });

  factory AdminKpiModel.fromJson(Map<String, dynamic> json) {
    return AdminKpiModel(
      totalUsers: (json['total_users'] ?? 0) as int,
      adminCount: (json['admin_count'] ?? 0) as int,
      guestCount: (json['guest_count'] ?? 0) as int,
      totalRevenue: (json['total_revenue'] != null) ? (json['total_revenue'] as num).toDouble() : 0.0,
      merchRevenue: (json['merch_revenue'] != null) ? (json['merch_revenue'] as num).toDouble() : 0.0,
      tierRevenue: (json['tier_revenue'] != null) ? (json['tier_revenue'] as num).toDouble() : 0.0,
      pendingApprovalsCount: (json['pending_approvals_count'] ?? 0) as int,
      pendingTiersCount: (json['pending_tiers_count'] ?? 0) as int,
      pendingOrdersCount: (json['pending_orders_count'] ?? 0) as int,
      activeStaffCount: (json['active_staff_count'] ?? 0) as int,
    );
  }
}

class AdminActiveStaffModel {
  final dynamic id;
  final dynamic userId;
  final String userName;
  final String userEmail;
  final String userRole;
  final String projectName;
  final String projectColor;
  final String status;
  final String? clockIn;
  final int? clockInEpoch;

  AdminActiveStaffModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.userRole,
    required this.projectName,
    required this.projectColor,
    required this.status,
    this.clockIn,
    this.clockInEpoch,
  });

  factory AdminActiveStaffModel.fromJson(Map<String, dynamic> json) {
    return AdminActiveStaffModel(
      id: json['id'],
      userId: json['user_id'],
      userName: json['user_name'] ?? 'Staff Member',
      userEmail: json['user_email'] ?? '',
      userRole: json['user_role'] ?? 'admin',
      projectName: (json['project_name'] ?? 'General').toString(),
      projectColor: (json['project_color'] ?? '#00dbe9').toString(),
      status: json['status'] ?? 'working',
      clockIn: json['clock_in'],
      clockInEpoch: json['clock_in_epoch'] != null ? (json['clock_in_epoch'] as num).toInt() : null,
    );
  }

  bool get isOnBreak => status.toLowerCase() == 'on_break';
  bool get isWorking => status.toLowerCase() == 'working';
}

class AdminPendingItemModel {
  final dynamic id;
  final String type; // 'tier_purchase' or 'merch_order'
  final String title;
  final String userName;
  final String userEmail;
  final double amount;
  final String paymentMethod;
  final String? createdAt;

  AdminPendingItemModel({
    required this.id,
    required this.type,
    required this.title,
    required this.userName,
    required this.userEmail,
    required this.amount,
    required this.paymentMethod,
    this.createdAt,
  });

  factory AdminPendingItemModel.fromJson(Map<String, dynamic> json) {
    return AdminPendingItemModel(
      id: json['id'],
      type: json['type'] ?? 'tier_purchase',
      title: json['title'] ?? 'Pending Item',
      userName: json['user_name'] ?? '',
      userEmail: json['user_email'] ?? '',
      amount: (json['amount'] != null) ? (json['amount'] as num).toDouble() : 0.0,
      paymentMethod: json['payment_method'] ?? 'Manual',
      createdAt: json['created_at'],
    );
  }

  bool get isTierPurchase => type == 'tier_purchase';
  bool get isMerchOrder => type == 'merch_order';
}

class AdminMemberItemModel {
  final dynamic id;
  final String name;
  final String email;
  final String role;
  final String? createdAt;
  final String? avatarUrl;

  AdminMemberItemModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.createdAt,
    this.avatarUrl,
  });

  factory AdminMemberItemModel.fromJson(Map<String, dynamic> json) {
    return AdminMemberItemModel(
      id: json['id'],
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? 'guest',
      createdAt: json['created_at'],
      avatarUrl: json['avatar_url'],
    );
  }
}

class AdminRoleModel {
  final int id;
  final String name;
  final String description;
  final Map<String, bool> permissions;
  final int usersCount;

  AdminRoleModel({
    required this.id,
    required this.name,
    required this.description,
    required this.permissions,
    required this.usersCount,
  });

  factory AdminRoleModel.fromJson(Map<String, dynamic> json) {
    final rawPerms = json['permissions'];
    return AdminRoleModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      permissions: rawPerms is Map
          ? rawPerms.map((k, v) => MapEntry(k.toString(), v == true || v == 1))
          : const {},
      usersCount: (json['users_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class PermissionGroupModel {
  final String title;
  final Map<String, String> items;

  PermissionGroupModel({required this.title, required this.items});
}

class RevenueChartPointModel {
  final String date;
  final String label;
  final double merch;
  final double tiers;
  final double total;

  RevenueChartPointModel({
    required this.date,
    required this.label,
    required this.merch,
    required this.tiers,
    required this.total,
  });

  factory RevenueChartPointModel.fromJson(Map<String, dynamic> json) {
    return RevenueChartPointModel(
      date: (json['date'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      merch: (json['merch'] as num?)?.toDouble() ?? 0.0,
      tiers: (json['tiers'] as num?)?.toDouble() ?? 0.0,
      total: (json['total'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class SignupChartPointModel {
  final String date;
  final String label;
  final int count;

  SignupChartPointModel({
    required this.date,
    required this.label,
    required this.count,
  });

  factory SignupChartPointModel.fromJson(Map<String, dynamic> json) {
    return SignupChartPointModel(
      date: (json['date'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminChartsModel {
  final List<RevenueChartPointModel> revenue7d;
  final List<RevenueChartPointModel> revenue6m;
  final List<SignupChartPointModel> signups7d;

  AdminChartsModel({
    required this.revenue7d,
    required this.revenue6m,
    required this.signups7d,
  });

  factory AdminChartsModel.fromJson(Map<String, dynamic> json) {
    return AdminChartsModel(
      revenue7d: (json['revenue_7d'] as List? ?? [])
          .map((e) => RevenueChartPointModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      revenue6m: (json['revenue_6m'] as List? ?? [])
          .map((e) => RevenueChartPointModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      signups7d: (json['signups_7d'] as List? ?? [])
          .map((e) => SignupChartPointModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

