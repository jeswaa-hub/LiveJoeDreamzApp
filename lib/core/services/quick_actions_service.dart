import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

/// Manages native Home Screen Quick Actions (long-press app icon shortcuts)
/// on iOS (UIApplicationShortcutItem) and Android (ShortcutManager).
class QuickActionsService {
  QuickActionsService._();
  static final QuickActionsService instance = QuickActionsService._();

  static const String actionNewJournal = 'action_new_journal';
  static const String actionBookClub = 'action_book_club';
  static const String actionWatchMedia = 'action_watch_media';
  static const String actionNotifications = 'action_notifications';

  final QuickActions _quickActions = const QuickActions();
  final ValueNotifier<String?> pendingAction = ValueNotifier<String?>(null);
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    _initialized = true;

    try {
      await _quickActions.initialize((String shortcutType) {
        if (shortcutType.isNotEmpty) {
          pendingAction.value = shortcutType;
        }
      });

      await _quickActions.setShortcutItems(const <ShortcutItem>[
        ShortcutItem(
          type: actionNewJournal,
          localizedTitle: 'New Journal Entry',
        ),
        ShortcutItem(
          type: actionBookClub,
          localizedTitle: 'D.R.E.A.M Book Club',
        ),
        ShortcutItem(
          type: actionWatchMedia,
          localizedTitle: 'Watch Media',
        ),
        ShortcutItem(
          type: actionNotifications,
          localizedTitle: 'Notifications',
        ),
      ]);
    } catch (e) {
      debugPrint('[QuickActionsService] Init skipped: $e');
    }
  }

  /// Atomically reads and clears the pending shortcut action.
  String? consumeAction() {
    final action = pendingAction.value;
    pendingAction.value = null;
    return action;
  }
}
