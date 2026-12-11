import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/widgets/dream_toast.dart';
import 'package:dream_community_app/features/newsletter/services/newsletter_service.dart';
import 'package:dream_community_app/shared/widgets/dream_network_image.dart';

class NewsletterScreen extends StatefulWidget {
  const NewsletterScreen({super.key});

  @override
  State<NewsletterScreen> createState() => _NewsletterScreenState();
}

class _NewsletterScreenState extends State<NewsletterScreen> {
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _service = NewsletterService();

  bool _isLoadingEditions = true;
  List<NewsletterEditionModel> _editions = [];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadEditions();
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString('user_data');
    if (userData == null || !mounted) return;

    try {
      final user = jsonDecode(userData) as Map<String, dynamic>;
      final email = user['email'] as String?;
      final phone = user['phone'] as String?;

      if (email != null && email.isNotEmpty) {
        _emailController.text = email;
      }
      if (phone != null && phone.isNotEmpty) {
        _phoneController.text = phone;
      }
    } catch (_) {}
  }

  Future<void> _loadEditions() async {
    if (mounted) setState(() => _isLoadingEditions = true);
    final items = await _service.fetchEditions();
    if (!mounted) return;
    setState(() {
      _editions = items;
      _isLoadingEditions = false;
    });
    // Warm disk cache for newsletter covers and pages
    DreamNetworkImage.prefetchAll(
      items.expand((e) => [e.coverUrl, ...e.imageUrls.take(2)]),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _showSubscribeModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 340),
        reverseDuration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (sheetCtx) {
        bool isSubmitting = false;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> handleSubmit() async {
              final email = _emailController.text.trim();
              final phone = _phoneController.text.trim();

              if (email.isEmpty || !email.contains('@')) {
                DreamToast.error(ctx, 'Please enter a valid email');
                return;
              }
              if (phone.isEmpty) {
                DreamToast.error(ctx, 'Phone number is required');
                return;
              }

              setModalState(() => isSubmitting = true);
              final message = await _service.subscribe(email: email, phone: phone);
              if (!ctx.mounted) return;
              setModalState(() => isSubmitting = false);

              if (message != null &&
                  (message.contains('success') ||
                      message.contains('Welcome') ||
                      message.contains('Already'))) {
                Navigator.of(ctx).pop();
                if (mounted) DreamToast.success(context, message);
              } else {
                DreamToast.error(ctx, message ?? 'Subscription failed');
              }
            }

            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            final safeBottom = MediaQuery.of(ctx).padding.bottom;

            return Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(22, 12, 22, 24 + bottomInset + safeBottom),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1626),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(color: AppColors.cyan.withValues(alpha: 0.28), width: 1.2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.55),
                    blurRadius: 28,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: AppColors.cyan.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Icon(
                          Icons.mark_email_unread_outlined,
                          color: AppColors.cyan,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Stay in the Loop',
                          style: AppColors.soraBold(17).copyWith(color: Colors.white),
                        ),
                      ),
                      GestureDetector(
                        onTap: isSubmitting ? null : () => Navigator.of(ctx).pop(),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'EMAIL',
                    style: AppColors.geistBold(10).copyWith(
                      color: AppColors.textMuted,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: AppColors.geistMedium(14).copyWith(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'you@email.com',
                      hintStyle: AppColors.geistMedium(14).copyWith(
                        color: AppColors.textMuted.withValues(alpha: 0.5),
                      ),
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                        color: AppColors.textMuted,
                        size: 18,
                      ),
                      filled: true,
                      fillColor: AppColors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColors.surfaceBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColors.surfaceBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.cyan),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'PHONE',
                    style: AppColors.geistBold(10).copyWith(
                      color: AppColors.textMuted,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: AppColors.geistMedium(14).copyWith(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: '+63 9XX XXX XXXX',
                      hintStyle: AppColors.geistMedium(14).copyWith(
                        color: AppColors.textMuted.withValues(alpha: 0.5),
                      ),
                      prefixIcon: const Icon(
                        Icons.phone_outlined,
                        color: AppColors.textMuted,
                        size: 18,
                      ),
                      filled: true,
                      fillColor: AppColors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColors.surfaceBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColors.surfaceBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.cyan),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: isSubmitting ? null : handleSubmit,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.cyan,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.cyan.withValues(alpha: 0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.background,
                                ),
                              )
                            : Text(
                                'SUBSCRIBE',
                                style: AppColors.geistBold(12).copyWith(
                                  color: AppColors.background,
                                  letterSpacing: 1.5,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openEditionReader(NewsletterEditionModel edition) {
    if (edition.imageUrls.isEmpty) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) =>
            _NewsletterImageReaderScreen(edition: edition),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('D.R.E.A.M Newsletter', style: AppColors.soraBold(16)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.mark_email_unread_outlined,
              color: AppColors.cyan,
              size: 20,
            ),
            tooltip: 'Subscribe',
            onPressed: _showSubscribeModal,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.cyan,
        backgroundColor: AppColors.surface,
        onRefresh: _loadEditions,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            if (_isLoadingEditions) ...[
              const SizedBox(height: 60),
              const Center(
                child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2),
              ),
            ] else if (_editions.isEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.newspaper_rounded,
                      color: AppColors.cyan.withValues(alpha: 0.55),
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text('No newsletter editions yet', style: AppColors.soraBold(15)),
                    const SizedBox(height: 6),
                    Text(
                      'New editions will appear here as soon as they are published.',
                      textAlign: TextAlign.center,
                      style: AppColors.hankenMedium(13).copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: _showSubscribeModal,
                icon: const Icon(Icons.email_outlined, color: AppColors.cyan, size: 16),
                label: Text(
                  'Subscribe for email updates',
                  style: AppColors.geistMedium(12).copyWith(color: AppColors.cyan),
                ),
              ),
            ] else ...[
              ..._editions.map(_buildEditionCard),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _showSubscribeModal,
                icon: const Icon(Icons.email_outlined, color: AppColors.cyan, size: 16),
                label: Text(
                  'Subscribe for email updates',
                  style: AppColors.geistMedium(12).copyWith(color: AppColors.cyan),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEditionCard(NewsletterEditionModel edition) {
    final pageCount = edition.imageUrls.length;

    return GestureDetector(
      onTap: () => _openEditionReader(edition),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (edition.coverUrl != null)
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 10,
                    child: DreamNetworkImage(
                      imageUrl: edition.coverUrl,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      cacheWidth: 900,
                      placeholder: (_) => Container(
                        color: AppColors.background,
                        child: Center(
                          child: Icon(
                            Icons.newspaper_rounded,
                            color: AppColors.cyan.withValues(alpha: 0.35),
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (pageCount > 1)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                        ),
                        child: Text(
                          '$pageCount pages',
                          style: AppColors.geistBold(10).copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (edition.issueDateLabel.isNotEmpty)
                    Text(
                      edition.issueDateLabel.toUpperCase(),
                      style: AppColors.geistBold(10).copyWith(
                        color: AppColors.cyan,
                        letterSpacing: 1.2,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(edition.title, style: AppColors.soraBold(16)),
                  if (edition.summary != null && edition.summary!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      edition.summary!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppColors.hankenMedium(13).copyWith(color: AppColors.textMuted),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        'Read Edition',
                        style: AppColors.geistBold(12).copyWith(color: AppColors.cyan),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_rounded, color: AppColors.cyan, size: 15),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewsletterImageReaderScreen extends StatefulWidget {
  final NewsletterEditionModel edition;

  const _NewsletterImageReaderScreen({required this.edition});

  @override
  State<_NewsletterImageReaderScreen> createState() => _NewsletterImageReaderScreenState();
}

class _NewsletterImageReaderScreenState extends State<_NewsletterImageReaderScreen> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.edition.imageUrls;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.edition.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppColors.soraBold(14),
            ),
            if (urls.length > 1)
              Text(
                'Page ${_currentPage + 1} of ${urls.length}',
                style: AppColors.geistMedium(11).copyWith(color: AppColors.cyan),
              ),
          ],
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: urls.length,
        onPageChanged: (index) => setState(() => _currentPage = index),
        itemBuilder: (context, index) {
          return InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: SizedBox.expand(
              child: DreamNetworkImage(
                imageUrl: urls[index],
                fit: BoxFit.contain,
                placeholder: (_) => const Center(
                  child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
