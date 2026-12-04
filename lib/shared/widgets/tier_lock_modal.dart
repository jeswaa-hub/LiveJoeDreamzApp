import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';

class TierLockModal extends StatelessWidget {
  final String featureName;

  const TierLockModal({
    super.key,
    this.featureName = 'Content',
  });

  static void show(BuildContext context, {String featureName = 'Content'}) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 340),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        return TierLockModal(featureName: featureName);
      },
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final isClosing = animation.status == AnimationStatus.reverse;

        final curvedScale = CurvedAnimation(
          parent: animation,
          curve: isClosing ? Curves.easeInCubic : Curves.easeOutBack,
        );
        final curvedSlide = CurvedAnimation(
          parent: animation,
          curve: isClosing ? Curves.easeInCubic : Curves.easeOutCubic,
        );
        final curvedFade = CurvedAnimation(
          parent: animation,
          curve: isClosing
              ? Curves.easeIn
              : const Interval(0.0, 0.65, curve: Curves.easeOut),
        );

        final scale = Tween<double>(
          begin: isClosing ? 0.92 : 0.90,
          end: 1.0,
        ).animate(curvedScale);

        final slide = Tween<Offset>(
          begin: Offset(0, isClosing ? 0.05 : 0.06),
          end: Offset.zero,
        ).animate(curvedSlide);

        final blurSigma = (animation.value * 5.0).clamp(0.0, 5.0);

        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: FadeTransition(
            opacity: curvedFade,
            child: SlideTransition(
              position: slide,
              child: ScaleTransition(
                scale: scale,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _resolveFeatureIcon() {
    final lower = featureName.toLowerCase();
    if (lower.contains('book')) return Icons.menu_book_outlined;
    if (lower.contains('chat')) return Icons.chat_bubble_outline_rounded;
    if (lower.contains('media') || lower.contains('episode') || lower.contains('video') || lower.contains('activit')) {
      return Icons.smart_display_outlined;
    }
    if (lower.contains('journal')) return Icons.auto_stories_outlined;
    return Icons.lock_outline_rounded;
  }

  Widget _staggeredItem(Animation<double>? routeAnim, double start, double end, Widget child) {
    if (routeAnim == null) return child;
    final curved = CurvedAnimation(
      parent: routeAnim,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (context, inner) {
        final t = curved.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 10 * (1.0 - t)),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final icon = _resolveFeatureIcon();
    final cleanFeatureName = featureName.replaceAll('D.R.E.A.M.', 'D.R.E.A.M');
    final routeAnim = ModalRoute.of(context)?.animation;

    return Dialog(
      backgroundColor: const Color(0xFF0A1929),
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08), width: 1.0),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Quiet Top-Right Close Button
            Align(
              alignment: Alignment.topRight,
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, color: Color(0xFF7B91A8), size: 20),
                ),
              ),
            ),

            const SizedBox(height: 4),

            // Clean Minimalist Feature Icon Badge (No Glow Halo)
            _staggeredItem(
              routeAnim,
              0.08,
              0.55,
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF051424),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
                child: Center(
                  child: Icon(
                    icon,
                    color: AppColors.cyan,
                    size: 26,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Eyebrow Label & Main Title
            _staggeredItem(
              routeAnim,
              0.16,
              0.65,
              Column(
                children: [
                  Text(
                    'COMMUNITY PACKAGE',
                    style: AppColors.geistBold(10).copyWith(
                      color: AppColors.cyan,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Unlock $cleanFeatureName',
                    style: AppColors.soraBold(20).copyWith(
                      color: const Color(0xFFF4F7FA),
                      height: 1.25,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Clean Matte Feature List Container (4 Items)
            _staggeredItem(
              routeAnim,
              0.26,
              0.82,
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF051424),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Column(
                  children: [
                    _perkRow(Icons.smart_display_outlined, 'Music Videos'),
                    _hairlineDivider(),
                    _perkRow(Icons.mic_none_rounded, 'D.R.E.A.M Podcast'),
                    _hairlineDivider(),
                    _perkRow(Icons.menu_book_outlined, 'D.R.E.A.M Book Club'),
                    _hairlineDivider(),
                    _perkRow(Icons.local_offer_outlined, 'Discount on D.R.E.A.M Merchandise'),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 22),

            // Primary Dominant CTA (Clean Solid Cyan, No Glow)
            _staggeredItem(
              routeAnim,
              0.38,
              1.0,
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, '/community-tier/pricing');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cyan,
                        foregroundColor: const Color(0xFF051424),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        'Buy Community Package',
                        style: AppColors.soraBold(14).copyWith(
                          color: const Color(0xFF051424),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    behavior: HitTestBehavior.opaque,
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
          ],
        ),
      ),
    );
  }

  Widget _hairlineDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: Colors.white.withValues(alpha: 0.05),
    );
  }

  Widget _perkRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(icon, color: AppColors.cyan, size: 19),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: AppColors.geistMedium(13).copyWith(
                color: const Color(0xFFF4F7FA),
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
