import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/models/journal_entry_model.dart';
import 'package:dream_community_app/features/journal/services/journal_entry_service.dart';
import 'package:dream_community_app/features/journal/screens/journal_entry_form_modal.dart';
import 'package:dream_community_app/features/journal/screens/journal_entry_detail_modal.dart';
import 'package:dream_community_app/features/journal/widgets/journal_paywall_modal.dart';
import 'package:dream_community_app/core/widgets/dream_toast.dart';
import 'package:dream_community_app/shared/widgets/skeleton.dart';
import 'package:dream_community_app/shared/widgets/dream_network_image.dart';
import 'package:dream_community_app/features/journal/widgets/journal_video_thumbnail.dart';

import 'package:dream_community_app/features/journal/screens/journal_checkout_screen.dart';
import 'package:dream_community_app/features/community_tier/services/tier_service.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/features/journal/widgets/dream_journal_fullscreen_cover.dart';
import 'package:dream_community_app/features/home/screens/community_hub_screen.dart';
import 'package:dream_community_app/core/services/pending_approval_sync_service.dart';

class JournalScreen extends StatefulWidget {
  final VoidCallback? onToggleCover;
  final VoidCallback? onNavigateCommunity;
  final VoidCallback? onNavigateHome;
  final ValueChanged<bool>? onCoverAnimationChanged;
  final VoidCallback? onJournalUnlocked;

  const JournalScreen({
    super.key,
    this.onToggleCover,
    this.onNavigateCommunity,
    this.onNavigateHome,
    this.onCoverAnimationChanged,
    this.onJournalUnlocked,
  });

  @override
  State<JournalScreen> createState() => JournalScreenState();
}

class JournalScreenState extends State<JournalScreen> with TickerProviderStateMixin {
  bool _isLoading = true;
  bool _hasAccess = true;
  bool _showCoverAnimation = true;
  double? _journalPrice;
  List<JournalEntryModel> _entries = [];
  String _activeFilterTab = 'all';
  String _selectedPillar = 'ALL';
  String _userName = 'Joshua';
  bool _isSearchVisible = false;
  String _searchQuery = '';
  String _searchMediaFilter = 'all'; // 'all', 'photos', 'videos'
  DateTime? _searchDateFilter;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  void showCover() {
    if (_hasAccess && mounted) {
      setState(() => _showCoverAnimation = true);
      widget.onCoverAnimationChanged?.call(true);
    }
  }

  Future<void> refresh() async {
    await _checkAccessAndLoad();
  }

  /// Opens the Add Journal Entry modal directly from a Home Screen Quick Action
  /// (or displays the unlock paywall if the user does not own the Journal package).
  Future<void> openNewEntryFromShortcut() async {
    final hasAccess = await _checkHasJournalAccess();
    if (!mounted) return;
    if (hasAccess && _showCoverAnimation) {
      setState(() => _showCoverAnimation = false);
      widget.onCoverAnimationChanged?.call(false);
    }
    await Future.delayed(const Duration(milliseconds: 80));
    if (mounted) {
      _openNewEntryModal();
    }
  }

  late AnimationController _paywallAnimController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onCoverAnimationChanged?.call(_showCoverAnimation);
      }
    });
    _paywallAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );

    _checkAccessAndLoad();
    PendingApprovalSyncService.instance.onAccessUnlocked.addListener(_onLiveAccessUnlocked);
  }

  void _onLiveAccessUnlocked() {
    if (PendingApprovalSyncService.instance.onAccessUnlocked.value && mounted) {
      _checkAccessAndLoad();
      widget.onJournalUnlocked?.call();
    }
  }

  @override
  void dispose() {
    PendingApprovalSyncService.instance.onAccessUnlocked.removeListener(_onLiveAccessUnlocked);
    _paywallAnimController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _checkAccessAndLoad() async {
    final info = await TierService().getJournalInfo();
    if (info != null && info['price'] != null && mounted) {
      setState(() {
        _journalPrice = (info['price'] as num).toDouble();
      });
    }

    final hasAccess = await _checkHasJournalAccess();
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataStr = prefs.getString('user_data');
      if (userDataStr != null) {
        final map = jsonDecode(userDataStr);
        final name = (map['name'] ?? '').toString().trim();
        if (name.isNotEmpty && mounted) {
          setState(() => _userName = name.split(' ').first);
        }
      }
    } catch (_) {}

    if (!hasAccess) {
      if (mounted) {
        setState(() {
          _hasAccess = false;
          _isLoading = false;
        });
        _paywallAnimController.forward(from: 0.0);
      }
      return;
    }

    _loadEntries();
  }

  Future<void> _loadEntries() async {
    final data = await JournalEntryService().getEntries();
    if (mounted) {
      setState(() {
        _entries = data;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleFavorite(JournalEntryModel entry) async {
    final oldFavorite = entry.isFavorite;
    final newFavorite = !oldFavorite;

    setState(() {
      final idx = _entries.indexWhere((e) => e.id == entry.id);
      if (idx != -1) {
        _entries[idx] = entry.copyWith(isFavorite: newFavorite);
      }
    });

    DreamToast.success(
      context,
      newFavorite ? 'Added to favorites' : 'Removed from favorites',
    );

    final success = await JournalEntryService().toggleFavorite(entry.id);
    if (!success && mounted) {
      setState(() {
        final idx = _entries.indexWhere((e) => e.id == entry.id);
        if (idx != -1) {
          _entries[idx] = entry.copyWith(isFavorite: oldFavorite);
        }
      });
      DreamToast.error(context, 'Failed to update favorite status');
    }
  }

  static const List<String> _fullMonthNames = [
    '', 'january', 'february', 'march', 'april', 'may', 'june',
    'july', 'august', 'september', 'october', 'november', 'december',
  ];

  String _searchableDateText(String rawDate) {
    final dt = DateTime.tryParse(rawDate);
    if (dt == null) return rawDate.toLowerCase();
    final fullMonth = _fullMonthNames[dt.month];
    final shortMonth = _getMonthName(dt.month).toLowerCase();
    final dayPadded = dt.day.toString().padLeft(2, '0');
    final monthPadded = dt.month.toString().padLeft(2, '0');
    return '$rawDate $fullMonth ${dt.day} ${dt.year} $fullMonth $dayPadded $shortMonth ${dt.day} $shortMonth $dayPadded $monthPadded/$dayPadded/${dt.year} ${dt.month}/${dt.day}/${dt.year} $monthPadded/$dayPadded ${dt.month}/${dt.day}';
  }

  List<JournalEntryModel> get _filteredEntries {
    var list = _entries;
    if (_activeFilterTab == 'favorites') {
      list = list.where((e) => e.isFavorite == true).toList();
    }
    if (_searchMediaFilter == 'photos') {
      list = list.where((e) => e.media.any((m) => !m.isVideo)).toList();
    } else if (_searchMediaFilter == 'videos') {
      list = list.where((e) => e.media.any((m) => m.isVideo)).toList();
    }
    if (_searchDateFilter != null) {
      final targetYmd =
          '${_searchDateFilter!.year.toString().padLeft(4, '0')}-${_searchDateFilter!.month.toString().padLeft(2, '0')}-${_searchDateFilter!.day.toString().padLeft(2, '0')}';
      list = list.where((e) => e.entryDate.startsWith(targetYmd)).toList();
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((e) {
        final haystack = [
          e.displayTitle,
          e.dream ?? '',
          e.destination ?? '',
          e.reason ?? '',
          e.energy ?? '',
          e.amigos ?? '',
          e.mindset ?? '',
          _searchableDateText(e.entryDate),
        ].join(' ').toLowerCase();
        return haystack.contains(q);
      }).toList();
    }
    if (_selectedPillar == 'ALL') return list;
    return list.where((e) {
      switch (_selectedPillar) {
        case 'D':
          return (e.dream != null && e.dream!.isNotEmpty) ||
              (e.destination != null && e.destination!.isNotEmpty) ||
              e.media.any((m) => m.fieldName == 'destination' || m.fieldName == 'dream');
        case 'R':
          return (e.reason != null && e.reason!.isNotEmpty) ||
              e.media.any((m) => m.fieldName == 'reason');
        case 'E':
          return (e.energy != null && e.energy!.isNotEmpty) ||
              e.media.any((m) => m.fieldName == 'energy');
        case 'A':
          return (e.amigos != null && e.amigos!.isNotEmpty) ||
              e.media.any((m) => m.fieldName == 'amigos');
        case 'M':
          return (e.mindset != null && e.mindset!.isNotEmpty) ||
              e.media.any((m) => m.fieldName == 'mindset');
        default:
          return true;
      }
    }).toList();
  }

  void _toggleSearch() {
    setState(() {
      _isSearchVisible = !_isSearchVisible;
      if (!_isSearchVisible) {
        _searchController.clear();
        _searchQuery = '';
        _searchMediaFilter = 'all';
        _searchDateFilter = null;
        _searchFocusNode.unfocus();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocusNode.requestFocus();
        });
      }
    });
  }

  Future<void> _pickSearchDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _searchDateFilter ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      helpText: 'JUMP TO JOURNAL DATE',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.cyan,
              onPrimary: Color(0xFF051424),
              surface: Color(0xFF0A1929),
              onSurface: Colors.white,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: Color(0xFF0A1929),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _searchDateFilter = picked);
    }
  }

  void _toggleFavoritesFilter() {
    setState(() {
      _activeFilterTab = _activeFilterTab == 'favorites' ? 'all' : 'favorites';
    });
  }

  Future<bool> _checkHasJournalAccess() async {
    // Local pref fallback — set immediately after purchase
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('has_journal_access') == true) return true;

    // Check cached user_data
    final userDataStr = prefs.getString('user_data');
    if (userDataStr != null) {
      final map = jsonDecode(userDataStr);
      if (map['has_journal_access'] == true || map['hasJournalAccess'] == true) {
        return true;
      }
    }

    // Authoritative server check
    try {
      final user = await AuthService().getCurrentUser();
      if (user != null && user.hasJournalAccess) return true;
    } catch (_) {}

    return false;
  }

  void _openNewEntryModal() async {
    final hasAccess = await _checkHasJournalAccess();
    if (!hasAccess) {
      if (mounted) {
        JournalPaywallModal.show(context, onUnlocked: () {
          _openNewEntryModal();
        });
      }
      return;
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => JournalEntryFormModal(
        onSaved: () => _loadEntries(),
      ),
    );
  }

  void _openEditEntryModal(JournalEntryModel entry) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => JournalEntryFormModal(
        onSaved: () => _loadEntries(),
        entry: entry,
      ),
    );
  }

  void _confirmDelete(int entryId) {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: const Color(0xFF071829),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.pink.withOpacity(0.4)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.pink.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.delete_outline_rounded, color: AppColors.pink, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Delete Entry?', style: AppColors.soraBold(16).copyWith(color: Colors.white)),
            ),
          ],
        ),
        content: Text(
          'This action cannot be undone. The entry and all attachments will be permanently removed.',
          style: AppColors.geistMedium(13).copyWith(color: AppColors.textMuted),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: Text('Cancel', style: AppColors.geistMedium(13).copyWith(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dCtx);
              final success = await JournalEntryService().deleteEntry(entryId);
              if (success && mounted) {
                DreamToast.success(context, 'Entry deleted');
                _loadEntries();
              } else if (mounted) {
                DreamToast.error(context, 'Failed to delete entry');
              }
            },
            child: Text('Delete', style: AppColors.geistBold(13).copyWith(color: AppColors.pink)),
          ),
        ],
      ),
    );
  }

  void _showEntryDetail(JournalEntryModel entry) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => JournalEntryDetailModal(
        entry: entry,
        onEdit: () => _openEditEntryModal(entry),
        onDelete: () => _confirmDelete(entry.id),
      ),
    );
  }

  Widget _paywallStagger({
    required double start,
    required double end,
    required Widget child,
    double slideY = 14.0,
    bool scaleIn = false,
  }) {
    final curved = CurvedAnimation(
      parent: _paywallAnimController,
      curve: Interval(start, end, curve: scaleIn ? Curves.easeOutBack : Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (context, inner) {
        final t = curved.value;
        final opacity = t.clamp(0.0, 1.0);
        Widget transformed = Transform.translate(
          offset: Offset(0, slideY * (1.0 - t)),
          child: inner,
        );
        if (scaleIn) {
          transformed = Transform.scale(
            scale: 0.86 + (0.14 * t),
            child: transformed,
          );
        }
        return Opacity(opacity: opacity, child: transformed);
      },
      child: child,
    );
  }

  Widget _paywallFeatureRow(IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      child: Row(
        children: [
          Icon(icon, color: AppColors.cyan, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: AppColors.geistMedium(13.5).copyWith(
                color: const Color(0xFFF4F7FA),
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paywallDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 18,
      endIndent: 18,
      color: Colors.white.withValues(alpha: 0.05),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasAccess) {
      if (_paywallAnimController.status == AnimationStatus.dismissed) {
        _paywallAnimController.forward();
      }

      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 44, 22, 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),

                      // Clean Minimalist Circular Book Badge (No Glow Halo)
                      _paywallStagger(
                        start: 0.0,
                        end: 0.48,
                        slideY: 10,
                        scaleIn: true,
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A1929),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.09),
                              width: 1.0,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.menu_book_outlined,
                              color: AppColors.cyan,
                              size: 30,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Eyebrow + Title + Price
                      _paywallStagger(
                        start: 0.12,
                        end: 0.58,
                        child: Column(
                          children: [
                            Text(
                              'LIFETIME ACCESS',
                              style: AppColors.geistBold(10).copyWith(
                                color: AppColors.cyan,
                                letterSpacing: 1.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'D.R.E.A.M Journal',
                              style: AppColors.soraBold(24).copyWith(
                                color: const Color(0xFFF4F7FA),
                                letterSpacing: -0.2,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _journalPrice == null
                                  ? 'One-time purchase'
                                  : '\$${_journalPrice!.toStringAsFixed(2)} · One-time purchase',
                              style: AppColors.geistMedium(13).copyWith(
                                color: const Color(0xFF7B91A8),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Single Unified Matte Feature Card (4 Scannable Rows)
                      _paywallStagger(
                        start: 0.22,
                        end: 0.78,
                        slideY: 16,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A1929),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.06),
                              width: 1.0,
                            ),
                          ),
                          child: Column(
                            children: [
                              _paywallStagger(
                                start: 0.28,
                                end: 0.72,
                                slideY: 8,
                                child: _paywallFeatureRow(Icons.edit_outlined, 'Daily Guided Reflection'),
                              ),
                              _paywallDivider(),
                              _paywallStagger(
                                start: 0.36,
                                end: 0.80,
                                slideY: 8,
                                child: _paywallFeatureRow(Icons.perm_media_outlined, 'Photo & Video Attachments'),
                              ),
                              _paywallDivider(),
                              _paywallStagger(
                                start: 0.44,
                                end: 0.88,
                                slideY: 8,
                                child: _paywallFeatureRow(Icons.lock_outline_rounded, '100% Private & Personal'),
                              ),
                              _paywallDivider(),
                              _paywallStagger(
                                start: 0.52,
                                end: 0.96,
                                slideY: 8,
                                child: _paywallFeatureRow(Icons.all_inclusive_rounded, 'Unlimited Lifetime Entries'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Calm Bottom Action Area
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
                child: _paywallStagger(
                  start: 0.46,
                  end: 1.0,
                  slideY: 14,
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: () async {
                            final unlocked = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => JournalCheckoutScreen(
                                  onUnlocked: () {
                                    if (mounted) {
                                      setState(() => _hasAccess = true);
                                      _loadEntries();
                                    }
                                    widget.onJournalUnlocked?.call();
                                  },
                                ),
                              ),
                            );

                            if (unlocked == true && mounted) {
                              setState(() => _hasAccess = true);
                              _loadEntries();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.cyan,
                            foregroundColor: const Color(0xFF051424),
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(
                            _journalPrice == null
                                ? 'Unlock Lifetime Access'
                                : 'Unlock for \$${_journalPrice!.toStringAsFixed(2)}',
                            style: AppColors.soraBold(14).copyWith(
                              color: const Color(0xFF051424),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (widget.onNavigateHome != null) {
                            widget.onNavigateHome!();
                          } else if (widget.onNavigateCommunity != null) {
                            widget.onNavigateCommunity!();
                          } else {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(builder: (_) => const CommunityHubScreen(initialIndex: 0)),
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                          child: Text(
                            'Maybe later',
                            style: AppColors.geistMedium(13).copyWith(
                              color: const Color(0xFF7B91A8),
                            ),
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
      );
    }

    final filtered = _filteredEntries;
    final isFavoritesOnly = _activeFilterTab == 'favorites';

    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppColors.background,
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(bottom: 70),
            child: FloatingActionButton(
              heroTag: 'journal_fab',
              onPressed: _openNewEntryModal,
              backgroundColor: AppColors.cyan,
              elevation: 3,
              highlightElevation: 5,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, color: AppColors.background, size: 28),
            ),
          ),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadEntries,
              color: AppColors.cyan,
              backgroundColor: AppColors.surface,
              child: Column(
                children: [
                  // Minimalist Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'D.R.E.A.M Journal',
                                  style: AppColors.soraBold(22).copyWith(
                                    color: const Color(0xFFF4F7FA),
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isFavoritesOnly
                                    ? '${filtered.length} ${filtered.length == 1 ? 'favorite' : 'favorites'}'
                                    : '${filtered.length} ${filtered.length == 1 ? 'entry' : 'entries'}',
                                style: AppColors.geistMedium(12).copyWith(
                                  color: isFavoritesOnly
                                      ? const Color(0xFFF5C451)
                                      : const Color(0xFF7B91A8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Search toggle button
                        IconButton(
                          onPressed: _toggleSearch,
                          tooltip: 'Search entries',
                          splashRadius: 20,
                          icon: Icon(
                            _isSearchVisible ? Icons.close_rounded : Icons.search_rounded,
                            color: _isSearchVisible ? AppColors.cyan : const Color(0xFF7B91A8),
                            size: 22,
                          ),
                        ),
                        // Favorites filter button
                        IconButton(
                          onPressed: _toggleFavoritesFilter,
                          tooltip: isFavoritesOnly ? 'Show all entries' : 'Show favorites',
                          splashRadius: 20,
                          icon: Icon(
                            isFavoritesOnly ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: isFavoritesOnly
                                ? const Color(0xFFF5C451)
                                : const Color(0xFF7B91A8),
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // WhatsApp-Style Smart Search Bar + Quick Filters (collapsible)
                  if (_isSearchVisible) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1929),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _searchQuery.isNotEmpty || _searchDateFilter != null
                                ? AppColors.cyan.withValues(alpha: 0.40)
                                : Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                focusNode: _searchFocusNode,
                                onChanged: (v) => setState(() => _searchQuery = v),
                                style: AppColors.geistMedium(13).copyWith(
                                  color: const Color(0xFFF4F7FA),
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Search dream, keyword, or date (e.g. Dec 14)...',
                                  hintStyle: AppColors.geistMedium(12.5).copyWith(
                                    color: const Color(0xFF52657A),
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    color: Color(0xFF52657A),
                                    size: 18,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            ),
                            if (_searchQuery.isNotEmpty)
                              IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                                tooltip: 'Clear search',
                                splashRadius: 18,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: Color(0xFF7B91A8),
                                  size: 16,
                                ),
                              ),
                            // Jump-to-Date Calendar Button (WhatsApp style)
                            IconButton(
                              onPressed: _pickSearchDate,
                              tooltip: 'Filter by date',
                              splashRadius: 18,
                              icon: Icon(
                                Icons.calendar_today_rounded,
                                color: _searchDateFilter != null
                                    ? AppColors.cyan
                                    : const Color(0xFF7B91A8),
                                size: 17,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // WhatsApp-Style Quick Filter Chips (Photos / Videos / Favorites / Date)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _searchQuickFilterChip(
                              icon: Icons.photo_outlined,
                              label: 'Photos',
                              isSelected: _searchMediaFilter == 'photos',
                              onTap: () => setState(() {
                                _searchMediaFilter =
                                    _searchMediaFilter == 'photos' ? 'all' : 'photos';
                              }),
                            ),
                            const SizedBox(width: 8),
                            _searchQuickFilterChip(
                              icon: Icons.videocam_outlined,
                              label: 'Videos',
                              isSelected: _searchMediaFilter == 'videos',
                              onTap: () => setState(() {
                                _searchMediaFilter =
                                    _searchMediaFilter == 'videos' ? 'all' : 'videos';
                              }),
                            ),
                            const SizedBox(width: 8),
                            _searchQuickFilterChip(
                              icon: Icons.star_outline_rounded,
                              label: 'Favorites',
                              isSelected: isFavoritesOnly,
                              onTap: _toggleFavoritesFilter,
                            ),
                            if (_searchDateFilter != null) ...[
                              const SizedBox(width: 8),
                              _searchQuickFilterChip(
                                icon: Icons.event_rounded,
                                label:
                                    '${_getMonthName(_searchDateFilter!.month)} ${_searchDateFilter!.day}',
                                isSelected: true,
                                showClose: true,
                                onTap: () => setState(() => _searchDateFilter = null),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Clean Minimal Filter Bar (All / D / R / E / A / M)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _filterChip('ALL', 'All'),
                          const SizedBox(width: 8),
                          _filterChip('D', 'D'),
                          const SizedBox(width: 8),
                          _filterChip('R', 'R'),
                          const SizedBox(width: 8),
                          _filterChip('E', 'E'),
                          const SizedBox(width: 8),
                          _filterChip('A', 'A'),
                          const SizedBox(width: 8),
                          _filterChip('M', 'M'),
                        ],
                      ),
                    ),
                  ),

                  // Entry List
                  Expanded(
                    child: _isLoading
                        ? _buildSkeleton()
                        : filtered.isEmpty
                            ? _buildEmptyState()
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final entry = filtered[index];
                                  if (_searchQuery.trim().isNotEmpty) {
                                    return _whatsappSearchResultCard(entry, _searchQuery.trim());
                                  }
                                  return _minimalistEntryCard(entry);
                                },
                              ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showCoverAnimation)
          Positioned.fill(
            child: DreamJournalFullScreenCover(
              userName: _userName,
              totalEntries: _entries.length,
              onOpenComplete: () {
                if (mounted) {
                  setState(() => _showCoverAnimation = false);
                  widget.onCoverAnimationChanged?.call(false);
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final isFavoritesOnly = _activeFilterTab == 'favorites';
    final hasSearch = _searchQuery.trim().isNotEmpty;

    final IconData icon = isFavoritesOnly
        ? Icons.star_outline_rounded
        : hasSearch
            ? Icons.search_off_rounded
            : Icons.menu_book_rounded;

    final String title = isFavoritesOnly
        ? 'No favorite entries yet'
        : hasSearch
            ? 'No matching entries'
            : 'No entries yet';

    final String subtitle = isFavoritesOnly
        ? 'Tap the star on any entry to pin it here'
        : hasSearch
            ? 'Try a different keyword or filter'
            : 'Tap + to create your first entry';

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 42, color: Colors.white.withValues(alpha: 0.16)),
            const SizedBox(height: 12),
            Text(
              title,
              style: AppColors.geistMedium(14).copyWith(color: const Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: AppColors.geistMedium(12).copyWith(color: const Color(0xFF52657A)),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final isSelected = _selectedPillar == value;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedPillar = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minWidth: 44),
        padding: EdgeInsets.symmetric(
          horizontal: value == 'ALL' ? 18 : 14,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.cyan : const Color(0xFF0A1929),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.cyan
                : Colors.white.withValues(alpha: 0.06),
            width: 1.0,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: AppColors.geistBold(12).copyWith(
              color: isSelected ? AppColors.background : const Color(0xFF8BA3B8),
            ),
          ),
        ),
      ),
    );
  }

  Widget _searchQuickFilterChip({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    bool showClose = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.cyan.withValues(alpha: 0.16)
              : const Color(0xFF0A1929),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? AppColors.cyan.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? AppColors.cyan : const Color(0xFF8BA3B8),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppColors.geistMedium(12).copyWith(
                color: isSelected ? AppColors.cyan : const Color(0xFFCBD5E1),
              ),
            ),
            if (showClose) ...[
              const SizedBox(width: 4),
              const Icon(Icons.close_rounded, size: 13, color: AppColors.cyan),
            ],
          ],
        ),
      ),
    );
  }

  /// Builds a highlighted TextSpan with every occurrence of [query] styled in bold cyan.
  TextSpan _buildHighlightedSpan(
    String text,
    String query,
    TextStyle baseStyle,
    TextStyle highlightStyle,
  ) {
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    if (lowerQuery.isEmpty) return TextSpan(text: text, style: baseStyle);

    final spans = <TextSpan>[];
    int start = 0;
    while (true) {
      final idx = lowerText.indexOf(lowerQuery, start);
      if (idx == -1) {
        if (start < text.length) {
          spans.add(TextSpan(text: text.substring(start), style: baseStyle));
        }
        break;
      }
      if (idx > start) {
        spans.add(TextSpan(text: text.substring(start, idx), style: baseStyle));
      }
      spans.add(
        TextSpan(
          text: text.substring(idx, idx + query.length),
          style: highlightStyle,
        ),
      );
      start = idx + query.length;
    }
    return TextSpan(children: spans);
  }

  /// Finds the best matching section & snippet around [query] for WhatsApp-style search results.
  ({String section, String snippet}) _findSearchMatchSnippet(
    JournalEntryModel entry,
    String query,
  ) {
    final lowerQ = query.toLowerCase();
    final fields = <({String label, String? text})>[
      (label: 'DREAM', text: entry.dream),
      (label: 'D · Destination', text: entry.destination),
      (label: 'R · Reason', text: entry.reason),
      (label: 'E · Energy', text: entry.energy),
      (label: 'A · Amigos', text: entry.amigos),
      (label: 'M · Mindset', text: entry.mindset),
    ];

    for (final f in fields) {
      final raw = f.text?.trim();
      if (raw == null || raw.isEmpty) continue;
      final clean = raw.replaceAll(RegExp(r'\s+'), ' ');
      final idx = clean.toLowerCase().indexOf(lowerQ);
      if (idx != -1) {
        // Center snippet around the matched keyword
        final snippetStart = (idx - 32).clamp(0, clean.length);
        final snippetEnd = (idx + query.length + 72).clamp(0, clean.length);
        final prefix = snippetStart > 0 ? '...' : '';
        final suffix = snippetEnd < clean.length ? '...' : '';
        return (
          section: f.label,
          snippet: '$prefix${clean.substring(snippetStart, snippetEnd)}$suffix',
        );
      }
    }

    // Fallback when matched by date
    final preview = _getEntryPreview(entry) ?? entry.displayTitle;
    return (section: 'Date Match', snippet: preview);
  }

  /// WhatsApp-style search result row with bold cyan highlighted keyword + right media thumbnail.
  Widget _whatsappSearchResultCard(JournalEntryModel entry, String query) {
    final parsedDate = DateTime.tryParse(entry.entryDate);
    final dateLabel = parsedDate != null
        ? '${_getMonthName(parsedDate.month)} ${parsedDate.day}, ${parsedDate.year}'
        : entry.entryDate;
    final match = _findSearchMatchSnippet(entry, query);
    final firstMedia = entry.media.isNotEmpty ? entry.media.first : null;
    final hasPhoto = entry.media.any((m) => !m.isVideo);
    final hasVideo = entry.media.any((m) => m.isVideo);

    final titleBase = AppColors.soraBold(13.5).copyWith(color: const Color(0xFFF4F7FA));
    final titleHi = AppColors.soraBold(13.5).copyWith(color: AppColors.cyan);
    final bodyBase = AppColors.geistMedium(12.5).copyWith(
      color: const Color(0xFF94A3B8),
      height: 1.4,
    );
    final bodyHi = AppColors.geistBold(12.5).copyWith(
      color: AppColors.cyan,
      height: 1.4,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: const Color(0xFF0A1929),
          child: InkWell(
            onTap: () => _showEntryDetail(entry),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: RichText(
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                text: _buildHighlightedSpan(
                                  entry.displayTitle,
                                  query,
                                  titleBase,
                                  titleHi,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              dateLabel,
                              style: AppColors.geistMedium(11).copyWith(
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (hasPhoto || hasVideo) ...[
                              Padding(
                                padding: const EdgeInsets.only(top: 2, right: 5),
                                child: Icon(
                                  hasVideo ? Icons.videocam_outlined : Icons.photo_camera_outlined,
                                  size: 13,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                            Expanded(
                              child: RichText(
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                text: _buildHighlightedSpan(
                                  match.snippet,
                                  query,
                                  bodyBase,
                                  bodyHi,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          match.section,
                          style: AppColors.geistBold(10).copyWith(
                            color: AppColors.cyan.withValues(alpha: 0.75),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (firstMedia != null) ...[
                    const SizedBox(width: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 50,
                        height: 50,
                        child: firstMedia.isVideo
                            ? JournalVideoThumbnail(
                                videoUrl: firstMedia.fileUrl,
                                playIconSize: 16,
                                showVideoLabel: false,
                              )
                            : DreamNetworkImage(
                                imageUrl: firstMedia.fileUrl,
                                fit: BoxFit.cover,
                                cacheWidth: 160,
                                placeholder: (_) => Container(
                                  color: const Color(0xFF0E2238),
                                  child: const Icon(
                                    Icons.photo_outlined,
                                    size: 18,
                                    color: Color(0xFF52657A),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _getEntryPreview(JournalEntryModel entry) {
    final candidates = [
      entry.destination,
      entry.reason,
      entry.energy,
      entry.amigos,
      entry.mindset,
    ];
    for (final text in candidates) {
      if (text != null && text.trim().isNotEmpty) {
        final cleaned = text.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (cleaned != entry.displayTitle.trim()) {
          return cleaned;
        }
      }
    }
    return null;
  }

  Widget _minimalistEntryCard(JournalEntryModel entry) {
    final parsedDate = DateTime.tryParse(entry.entryDate);
    final monthStr = _getMonthName(parsedDate?.month);
    final dayStr = parsedDate != null ? parsedDate.day.toString().padLeft(2, '0') : '--';

    final hasD = (entry.dream != null && entry.dream!.isNotEmpty) ||
        (entry.destination != null && entry.destination!.isNotEmpty) ||
        entry.media.any((m) => m.fieldName == 'destination' || m.fieldName == 'dream');
    final hasR = (entry.reason != null && entry.reason!.isNotEmpty) ||
        entry.media.any((m) => m.fieldName == 'reason');
    final hasE = (entry.energy != null && entry.energy!.isNotEmpty) ||
        entry.media.any((m) => m.fieldName == 'energy');
    final hasA = (entry.amigos != null && entry.amigos!.isNotEmpty) ||
        entry.media.any((m) => m.fieldName == 'amigos');
    final hasM = (entry.mindset != null && entry.mindset!.isNotEmpty) ||
        entry.media.any((m) => m.fieldName == 'mindset');

    final activeLetters = <String>[
      if (hasD) 'D',
      if (hasR) 'R',
      if (hasE) 'E',
      if (hasA) 'A',
      if (hasM) 'M',
    ];

    final preview = _getEntryPreview(entry);
    final isFavorite = entry.isFavorite;
    final mediaCount = entry.media.length;
    const goldColor = Color(0xFFF5C451);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: const Color(0xFF0A1929),
          child: InkWell(
            onTap: () => _showEntryDetail(entry),
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isFavorite
                      ? goldColor.withValues(alpha: 0.28)
                      : Colors.white.withValues(alpha: 0.06),
                  width: 1.0,
                ),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Subtle warm-gold left accent bar when favorited
                    if (isFavorite)
                      Container(
                        width: 3,
                        color: goldColor,
                      ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isFavorite ? 13 : 16,
                          14,
                          14,
                          14,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Compact Date Column
                            SizedBox(
                              width: 42,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    monthStr,
                                    style: AppColors.geistBold(10).copyWith(
                                      color: const Color(0xFF7B91A8),
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dayStr,
                                    style: AppColors.soraBold(20).copyWith(
                                      color: const Color(0xFFF4F7FA),
                                      height: 1.05,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Subtle vertical hairline divider
                            Container(
                              width: 1,
                              height: 44,
                              margin: const EdgeInsets.symmetric(horizontal: 14),
                              color: Colors.white.withValues(alpha: 0.07),
                            ),
                            // Content Column
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    entry.displayTitle,
                                    style: AppColors.soraBold(14).copyWith(
                                      color: const Color(0xFFF4F7FA),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (preview != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      preview,
                                      style: AppColors.geistMedium(12).copyWith(
                                        color: const Color(0xFF7B91A8),
                                        height: 1.35,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  if (activeLetters.isNotEmpty || mediaCount > 0 || isFavorite) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        if (activeLetters.isNotEmpty)
                                          Text(
                                            activeLetters.join(' · '),
                                            style: AppColors.geistMedium(11).copyWith(
                                              color: const Color(0xFF8BA3B8),
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        if (mediaCount > 0) ...[
                                          if (activeLetters.isNotEmpty)
                                            Text(
                                              '·',
                                              style: AppColors.geistMedium(11).copyWith(
                                                color: const Color(0xFF52657A),
                                              ),
                                            ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.photo_outlined,
                                                size: 13,
                                                color: Color(0xFF7B91A8),
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                '$mediaCount',
                                                style: AppColors.geistMedium(11).copyWith(
                                                  color: const Color(0xFF7B91A8),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (isFavorite) ...[
                                          if (activeLetters.isNotEmpty || mediaCount > 0)
                                            Text(
                                              '·',
                                              style: AppColors.geistMedium(11).copyWith(
                                                color: const Color(0xFF52657A),
                                              ),
                                            ),
                                          Text(
                                            'Favorite',
                                            style: AppColors.geistBold(11).copyWith(
                                              color: goldColor,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Right Controls: Favorite Star + Chevron
                            Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _toggleFavorite(entry),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                                      color: isFavorite ? goldColor : const Color(0xFF52657A),
                                      size: 20,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Icon(
                                    Icons.chevron_right_rounded,
                                    color: Colors.white.withValues(alpha: 0.22),
                                    size: 18,
                                  ),
                                ),
                              ],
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
    );
  }

  Widget _buildSkeleton() {
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: 4,
      itemBuilder: (_, __) => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: SkeletonFeaturedCard(),
      ),
    );
  }

  String _getMonthName(int? month) {
    switch (month) {
      case 1: return 'JAN';
      case 2: return 'FEB';
      case 3: return 'MAR';
      case 4: return 'APR';
      case 5: return 'MAY';
      case 6: return 'JUN';
      case 7: return 'JUL';
      case 8: return 'AUG';
      case 9: return 'SEP';
      case 10: return 'OCT';
      case 11: return 'NOV';
      case 12: return 'DEC';
      default: return 'JOURNAL';
    }
  }
}
