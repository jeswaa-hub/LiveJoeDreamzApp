import 'package:flutter/material.dart';
import 'package:dream_community_app/core/models/user_model.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/features/chat/screens/chat_screen.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

/// Central access-guarded router for notification taps (In-App Banner, Notifications Screen,
/// Local Notifications, and FCM background/killed-state deep-links).
/// Prevents users or restricted admins from being redirected to pages they do not have access to.
class NotificationRouter {
  NotificationRouter._();

  static final AuthService _authService = AuthService();

  static Future<bool> navigate(BuildContext context, String? rawLink) async {
    final trimmed = (rawLink ?? '').trim();
    if (trimmed.isEmpty) return false;

    final user = await _authService.getCurrentUser();
    if (!context.mounted) return false;

    if (user == null) {
      return false;
    }

    Uri uri;
    try {
      uri = Uri.parse(trimmed);
    } catch (_) {
      uri = Uri(path: trimmed);
    }

    String path = uri.path;
    if (!path.startsWith('/')) {
      path = '/$path';
    }
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    final lowerPath = path.toLowerCase();

    // 1. Block web-only admin URLs from falling back into member CommunityHubScreen
    if (lowerPath.startsWith('/super-admin') || lowerPath.startsWith('/admin')) {
      if (user.isAdmin) {
        AppToast.show(context, 'View this update in your Admin Dashboard.', type: ToastType.info);
      } else {
        AppToast.show(context, 'You do not have access to this page.', type: ToastType.error);
      }
      return false;
    }

    // 2. Check known mobile routes against the logged-in user's role & tier access
    final accessCheck = _checkRouteAccess(user, lowerPath);
    if (!accessCheck.allowed) {
      if (accessCheck.message != null) {
        AppToast.show(context, accessCheck.message!, type: ToastType.error);
      }
      return false;
    }

    // 3. Only push recognized mobile routes (avoid dead-end fallback into wrong shell)
    if (!accessCheck.isKnownRoute) {
      debugPrint('[NotificationRouter] Blocked unknown/unsupported route: $trimmed');
      return false;
    }

    // 4. If user is already inside Book Club Chat, do NOT reload/push duplicate ChatScreen —
    // just trigger live refresh and highlight the target message with cyan border!
    if ((lowerPath == '/chat' || lowerPath.startsWith('/chat/') || lowerPath == '/book-club/chat') &&
        ChatScreen.isCurrentlyOpen) {
      final msgId = uri.queryParameters['message_id'];
      if (msgId != null && msgId.isNotEmpty) {
        ChatScreen.globalHighlightedMessageId.value = msgId;
      }
      ChatScreen.liveRefreshSignal.value++;
      return true;
    }

    await Navigator.of(context).pushNamed(trimmed);
    return true;
  }

  static _AccessResult _checkRouteAccess(UserModel user, String path) {
    // Always allowed for any authenticated user
    if (path == '/notifications' ||
        path == '/profile' ||
        path == '/podcast' ||
        path == '/podcast/apply' ||
        path == '/newsletter' ||
        path == '/community-tier' ||
        path == '/community-tier/pricing') {
      return const _AccessResult(allowed: true, isKnownRoute: true);
    }

    // Events
    if (path == '/events' ||
        path.startsWith('/events/') ||
        path == '/calendar/event' ||
        path.startsWith('/calendar/event/') ||
        path == '/upcoming-events' ||
        path.startsWith('/upcoming-events/')) {
      final ok = user.isAdmin ? user.hasAdminPermission('calendar_events') : user.hasEventsAccess;
      return _AccessResult(
        allowed: ok,
        isKnownRoute: true,
        message: ok ? null : 'You do not have access to Events.',
      );
    }

    // Book Club Chat
    if (path == '/chat' || path.startsWith('/chat/') || path == '/book-club/chat') {
      final ok = user.isAdmin
          ? (user.hasAdminPermission('group_chat') || user.hasAdminPermission('book_club'))
          : user.hasChatAccess;
      return _AccessResult(
        allowed: ok,
        isKnownRoute: true,
        message: ok ? null : 'You do not have access to Book Club Chat.',
      );
    }

    // Book Club
    if (path == '/book-club' || path.startsWith('/book-club/')) {
      final ok = user.isAdmin ? user.hasAdminPermission('book_club') : user.hasBookClubAccess;
      return _AccessResult(
        allowed: ok,
        isKnownRoute: true,
        message: ok ? null : 'You do not have access to Book Club.',
      );
    }

    // D.R.E.A.M. Journal
    if (path == '/journal' || path.startsWith('/journal/')) {
      final ok = user.isAdmin ? user.hasAdminPermission('dream_journal') : user.hasJournalAccess;
      return _AccessResult(
        allowed: ok,
        isKnownRoute: true,
        message: ok ? null : 'You do not have access to D.R.E.A.M. Journal.',
      );
    }

    // Activities
    if (path == '/activities' || path.startsWith('/activities/')) {
      final ok = user.isAdmin ? user.hasAdminPermission('dream_activities') : user.hasActivitiesAccess;
      return _AccessResult(
        allowed: ok,
        isKnownRoute: true,
        message: ok ? null : 'You do not have access to Activities.',
      );
    }

    // Merch
    if (path == '/merch' || path.startsWith('/merch/')) {
      final ok = user.isAdmin
          ? (user.hasAdminPermission('merch') || user.hasAdminPermission('orders'))
          : user.hasMerchAccess;
      return _AccessResult(
        allowed: ok,
        isKnownRoute: true,
        message: ok ? null : 'You do not have access to Merch.',
      );
    }

    // Home (member shell — block admins from getting pushed into member shell)
    if (path == '/home') {
      if (user.isAdmin) {
        return const _AccessResult(allowed: false, isKnownRoute: true);
      }
      return const _AccessResult(allowed: true, isKnownRoute: true);
    }

    return const _AccessResult(allowed: false, isKnownRoute: false);
  }
}

class _AccessResult {
  final bool allowed;
  final bool isKnownRoute;
  final String? message;

  const _AccessResult({
    required this.allowed,
    required this.isKnownRoute,
    this.message,
  });
}
