class ApiEndpoints {
  // Mobile Auth (Laravel-powered)
  static const String login = '/mobile/auth/login';
  static const String logout = '/mobile/auth/logout';
  static const String user = '/mobile/auth/user';
  static const String forgotPassword = '/mobile/auth/forgot-password';

  // Profile
  static const String profile = '/mobile/auth/profile';
  static const String changePassword = '/mobile/auth/password';
  static const String uploadAvatar = '/mobile/auth/avatar';
  static const String deleteAvatar = '/mobile/auth/avatar';
  static const String deleteAccount = '/mobile/auth/delete-account';

  // Content
  static const String activities = '/mobile/activities';
  static const String journals = '/mobile/journals';
  static const String podcasts = '/mobile/podcasts';
  static const String musicVideos = '/mobile/music-videos';

  // Community
  static const String events = '/mobile/events';

  // Commerce
  static const String merch = '/mobile/merch';
  static const String merchFeatured = '/mobile/merch/featured';

  // Chat
  static const String chatMessages = '/chat/messages';
  static const String chatMembers = '/chat/members';
  static const String chatPresence = '/chat/presence';
  static const String chatPrompts = '/chat/prompts';
  static String chatReportMessage(dynamic messageId) => '/chat/messages/$messageId/report';
  static String chatBlockUser(dynamic userId) => '/chat/users/$userId/block';
  static const String chatBlockedUsers = '/chat/blocked-users';

  // Newsletter
  static const String newsletterSubscribe = '/newsletter/subscribe';
  static const String newsletterEditions = '/newsletters';

  // Community Tier
  static const String communityTier = '/tier';
  static const String communityTierCheckEmail = '/tier/check-email';
  static const String journalPassInfo = '/journal-pass/info';

  // Notifications
  static const String notifications = '/notifications';

  // Podcast Guest Application
  static const String podcastApply = '/mobile/podcast/apply';
  static const String podcastBlockedMondays = '/mobile/podcast/blocked-mondays';

  // Events RSVP
  static const String eventRsvp = '/events';
  static const String myRsvps = '/events/my-rsvps';

  // Book Club
  static const String bookClub = '/mobile/book-club';

  // Admin Dashboard & Console
  static const String adminDashboardStats = '/admin/dashboard-stats';
  static const String adminUsers = '/admin/users';
  static String adminUpdateUserRole(dynamic userId) => '/admin/users/$userId/role';
  static const String adminRoles = '/admin/roles';
  static String adminRole(dynamic roleId) => '/admin/roles/$roleId';

  // Time Tracking Workspace (Admin & Super Admin Exclusive)
  static const String timeTrackingStatus = '/time-tracking/status';
  static const String timeTrackingClockIn = '/time-tracking/clock-in';
  static const String timeTrackingBreakStart = '/time-tracking/break/start';
  static const String timeTrackingBreakResume = '/time-tracking/break/resume';
  static const String timeTrackingShiftNote = '/time-tracking/shift-note';
  static const String timeTrackingClockOut = '/time-tracking/clock-out';
  static String timeTrackingStaffLimits(dynamic userId) => '/time-tracking/staff/$userId/limits';
  static const String timeTrackingProjects = '/time-tracking/projects';
  static String timeTrackingProject(dynamic id) => '/time-tracking/projects/$id';
  static const String timeTrackingWeeklyTimesheet = '/time-tracking/weekly-timesheet';
  static const String timeTrackingMonthlyTimesheet = '/time-tracking/monthly-timesheet';
  static const String timeTrackingManualTime = '/time-tracking/manual-time';
  static String timeTrackingLog(dynamic id) => '/time-tracking/logs/$id';
  static const String timeTrackingEodReports = '/time-tracking/eod-reports';
  static String timeTrackingEodReport(dynamic id) => '/time-tracking/eod-reports/$id';
  static String timeTrackingEodReview(dynamic id) => '/time-tracking/eod-reports/$id/review';
  static String timeTrackingForceClockOut(dynamic logId) => '/time-tracking/logs/$logId/force-clock-out';
}
