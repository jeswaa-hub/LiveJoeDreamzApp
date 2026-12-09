import 'package:dream_community_app/core/config/api_config.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final String? username;
  final String role;
  final String? dreamRole;
  final String? avatarUrl;
  final String? bio;
  final String? location;
  final String? website;
  final String? phone;
  final List<String>? interests;
  final int badgePoints;
  final bool showInDirectory;
  final String? tier;
  final int? adminRoleId;
  final String? adminRoleName;
  final Map<String, bool> adminPermissions;
  final bool hasAdminAccess;
  final bool hasJournalAccess;
  final bool isFreeTier;
  final bool hasCommunityAccess;
  final bool hasPodcastAccess;
  final bool hasActivitiesAccess;
  final bool hasJournalVideosAccess;
  final bool hasChatAccess;
  final bool hasEventsAccess;
  final bool hasMerchAccess;
  final bool hasBookClubAccess;
  final List<String> allowedRoutes;
  final int? createdAt;
  final bool isOnline;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.username,
    required this.role,
    this.dreamRole,
    this.avatarUrl,
    this.bio,
    this.location,
    this.website,
    this.phone,
    this.interests,
    this.badgePoints = 0,
    this.showInDirectory = true,
    this.tier,
    this.adminRoleId,
    this.adminRoleName,
    this.adminPermissions = const {},
    this.hasAdminAccess = false,
    this.hasJournalAccess = false,
    this.isFreeTier = true,
    this.hasCommunityAccess = false,
    this.hasPodcastAccess = false,
    this.hasActivitiesAccess = false,
    this.hasJournalVideosAccess = false,
    this.hasChatAccess = false,
    this.hasEventsAccess = false,
    this.hasMerchAccess = false,
    this.hasBookClubAccess = false,
    this.allowedRoutes = const [],
    this.createdAt,
    this.isOnline = false,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawTier = (json['tier'] ?? '').toString().toLowerCase().trim();
    final role = (json['role'] ?? '').toString().toLowerCase().trim();
    final isAdmin = role == 'admin' ||
        role == 'super_admin' ||
        json['has_admin_access'] == true ||
        json['hasAdminAccess'] == true;

    final allowedRoutes = json['allowed_routes'] != null
        ? List<String>.from(json['allowed_routes'])
        : (json['allowedRoutes'] != null ? List<String>.from(json['allowedRoutes']) : <String>[]);

    // STRICT PACKAGE ISOLATION:
    // - Community features ONLY unlock with the 'community' package (never diamond/gold/silver/journal)
    // - Journal ONLY unlocks with the 'journal' package (never diamond/gold/silver/community alone)
    final hasExplicitPackageFlags =
        json.containsKey('has_community_package') || json.containsKey('has_journal_package');

    final bool communityAccess;
    final bool journalAccess;

    if (hasExplicitPackageFlags) {
      communityAccess = isAdmin || json['has_community_package'] == true;
      journalAccess = isAdmin || json['has_journal_package'] == true;
    } else {
      // Backwards-compatible strict guard when connected to older API payloads
      communityAccess = isAdmin || rawTier == 'community';
      journalAccess = isAdmin || rawTier == 'journal';
    }

    // Podcast is 100% Free for everyone on the platform - NEVER locked!
    const podcastAccess = true;

    final activitiesAccess = isAdmin || communityAccess;
    final journalVideosAccess = isAdmin || communityAccess;
    final chatAccess = isAdmin || communityAccess;
    const eventsAccess = true;
    const merchAccess = true;
    final bookClubAccess = isAdmin || communityAccess;

    final freeTier = !isAdmin && !communityAccess && !journalAccess;

    return UserModel(
      id: json['id']?.toString() ?? json['_id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      username: json['username'],
      role: json['role'] ?? 'guest',
      dreamRole: json['dreamRole'] ?? json['dream_role'],
      avatarUrl: ApiConfig.resolveUrl(json['avatarUrl'] ?? json['avatar_url']),
      bio: json['bio'],
      location: json['location'],
      website: json['website'],
      phone: json['phone'],
      interests: json['interests'] != null
          ? List<String>.from(json['interests'])
          : null,
      badgePoints: json['badgePoints'] ?? json['badge_points'] ?? 0,
      showInDirectory: json['showInDirectory'] == true ||
          json['show_in_directory'] == true ||
          json['show_in_directory'] == 1,
      tier: json['tier'],
      adminRoleId: (json['admin_role_id'] as num?)?.toInt(),
      adminRoleName: json['admin_role_name']?.toString(),
      adminPermissions: json['admin_permissions'] is Map
          ? (json['admin_permissions'] as Map).map((k, v) => MapEntry(k.toString(), v == true || v == 1))
          : const {},
      hasAdminAccess: isAdmin,
      hasJournalAccess: journalAccess,
      isFreeTier: freeTier,
      hasCommunityAccess: communityAccess,
      hasPodcastAccess: podcastAccess,
      hasActivitiesAccess: activitiesAccess,
      hasJournalVideosAccess: journalVideosAccess,
      hasChatAccess: chatAccess,
      hasEventsAccess: eventsAccess,
      hasMerchAccess: merchAccess,
      hasBookClubAccess: bookClubAccess,
      allowedRoutes: allowedRoutes,
      createdAt: () {
        final raw = json['createdAt'] ?? json['created_at'];
        if (raw is int) return raw;
        if (raw is String) {
          final parsedInt = int.tryParse(raw);
          if (parsedInt != null) return parsedInt;
          return DateTime.tryParse(raw)?.millisecondsSinceEpoch;
        }
        return null;
      }(),
      isOnline: json['isOnline'] == true || json['is_online'] == true,
    );
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (parts.length == 1) {
      return parts[0][0].toUpperCase();
    }
    return '?';
  }

  String get displayName => name;

  String? get resolvedAvatarUrl {
    if (avatarUrl == null || avatarUrl!.isEmpty) return null;
    if (avatarUrl!.startsWith('http://') || avatarUrl!.startsWith('https://')) return avatarUrl;
    final encoded = avatarUrl!.split('/').map(Uri.encodeComponent).join('/');
    return '${ApiConfig.assetUrl}/$encoded';
  }

  bool get isTierMember => hasCommunityAccess || (!isFreeTier && tier != null && tier != 'free' && tier != 'guest' && tier!.isNotEmpty);

  bool get isSuperAdmin => role.toLowerCase() == 'super_admin';
  bool get isAdmin => role.toLowerCase() == 'admin' || isSuperAdmin || hasAdminAccess;

  bool hasAdminPermission(String key) {
    if (isSuperAdmin) return true;
    return adminPermissions[key] == true;
  }
}
