import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dream_community_app/core/models/user_model.dart';
import 'package:dream_community_app/features/home/screens/community_hub_screen.dart';
import 'package:dream_community_app/features/admin/screens/admin_dashboard_screen.dart';
import 'package:dream_community_app/features/auth/screens/login_screen.dart';
import 'package:dream_community_app/core/services/pending_approval_sync_service.dart';

/// Minimalist Threads-inspired App Launch Loading Screen for LiveJoeDreamz.
/// Sequence:
/// 1. Full jumping silhouette (center) fills smoothly feet -> fingertips in pure white.
/// 2. "LIVEJOEDREAMZ" (bottom) flows letter-by-letter in pure white to 100%.
/// 3. At 100%, the launch screen vibrates/shakes briefly, then opens bottom-to-top
///    with an organic distorted liquid-wave shape revealing the destination screen.
class AppLaunchLoadingScreen extends StatefulWidget {
  const AppLaunchLoadingScreen({super.key});

  @override
  State<AppLaunchLoadingScreen> createState() => _AppLaunchLoadingScreenState();
}

class _AppLaunchLoadingScreenState extends State<AppLaunchLoadingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _entryOpacity;
  late final Animation<double> _logoScale;

  late final AnimationController _fillController;
  late final Animation<double> _fillAnimation;

  late final AnimationController _shakeController;
  late final AnimationController _revealController;
  late final Animation<double> _revealAnimation;

  Widget? _destinationWidget;
  Completer<void>? _authCheckCompleter;

  @override
  void initState() {
    super.initState();

    // 1. Quiet spring pop-in
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _entryOpacity = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _entryController, curve: Curves.easeOutBack),
    );

    // 2. Smooth 0% -> 100% fill for silhouette + LIVEJOEDREAMZ
    _fillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1550),
    );
    _fillAnimation = CurvedAnimation(
      parent: _fillController,
      curve: Curves.easeInOutQuart,
    );

    // 3. Subtle energetic micro-shake on the silhouette once 100% loaded
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );

    // 4. Bottom-to-top distorted wave reveal
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _revealAnimation = CurvedAnimation(
      parent: _revealController,
      curve: Curves.easeInOutCubic,
    );

    _revealController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && _destinationWidget != null) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (_, _, _) => _destinationWidget!,
            transitionDuration: Duration.zero,
          ),
        );
      }
    });

    _authCheckCompleter = Completer<void>();
    _checkAuth();
    _runLaunchSequence();
  }

  Future<void> _checkAuth() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (!mounted) return;
      if (token != null && token.isNotEmpty) {
        PendingApprovalSyncService.instance.checkAndResumePending();
        final rawUser = prefs.getString('user_data');
        bool isAdmin = false;
        if (rawUser != null && rawUser.isNotEmpty) {
          try {
            final user = UserModel.fromJson(jsonDecode(rawUser));
            isAdmin = user.isAdmin;
          } catch (_) {}
        }
        setState(() {
          _destinationWidget = isAdmin
              ? const AdminDashboardScreen()
              : const CommunityHubScreen(initialIndex: 0);
        });
      } else {
        setState(() => _destinationWidget = const LoginScreen());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _destinationWidget = const LoginScreen());
      }
    } finally {
      if (!(_authCheckCompleter?.isCompleted ?? true)) {
        _authCheckCompleter?.complete();
      }
    }
  }

  Future<void> _runLaunchSequence() async {
    _entryController.forward();
    await Future.delayed(const Duration(milliseconds: 160));
    if (!mounted) return;

    // Fill silhouette & LIVEJOEDREAMZ to 100%
    await _fillController.forward();
    if (!mounted) return;

    if (_destinationWidget == null) {
      await _authCheckCompleter?.future;
    }
    if (!mounted) return;

    // Brief hold at full 100% white, then vibrate/shake!
    await Future.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    await _shakeController.forward();
    if (!mounted) return;

    // Open bottom-to-top with distorted wave shape
    _revealController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    _fillController.dispose();
    _shakeController.dispose();
    _revealController.dispose();
    super.dispose();
  }

  /// Rising pure-white fill inside Joe's full silhouette (reaches 100% solid white including fingertips)
  Widget _buildRisingSilhouette(double progress, double height) {
    if (progress >= 0.995) {
      return Image.asset(
        'assets/images/joe_silhouette_white.png',
        height: height,
        fit: BoxFit.contain,
      );
    }

    const feather = 0.14;
    final rawLead = progress * (1.0 + feather);
    final lead = rawLead.clamp(0.0, 1.0);
    final trail = (rawLead - feather).clamp(0.0, 1.0);

    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: 0.14,
            child: Image.asset(
              'assets/images/joe_silhouette_white.png',
              height: height,
              fit: BoxFit.contain,
            ),
          ),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) {
              return LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.white,
                  Colors.white,
                  Colors.white.withValues(alpha: 0.0),
                ],
                stops: [0.0, trail, lead],
              ).createShader(bounds);
            },
            child: Image.asset(
              'assets/images/joe_silhouette_white.png',
              height: height,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  /// Threads-inspired pure-white letter-by-letter flowing "LIVEJOEDREAMZ" (reaches 100% solid white!)
  Widget _buildFlowingWordmark(double progress, double fontSize) {
    final style = GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.4,
      height: 1.1,
    );

    if (progress >= 0.995) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'LIVEJOEDREAMZ',
          style: style.copyWith(color: Colors.white),
        ),
      );
    }

    const feather = 0.18;
    final rawLead = progress * (1.0 + feather);
    final lead = rawLead.clamp(0.0, 1.0);
    final trail = (rawLead - feather).clamp(0.0, 1.0);

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            'LIVEJOEDREAMZ',
            style: style.copyWith(color: Colors.white.withValues(alpha: 0.14)),
          ),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) {
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.white,
                  Colors.white,
                  Colors.white.withValues(alpha: 0.0),
                ],
                stops: [0.0, trail, lead],
              ).createShader(bounds);
            },
            child: Text(
              'LIVEJOEDREAMZ',
              style: style.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF051424),
      body: Stack(
        children: [
          // Layer 0: Destination screen already mounted behind the distorted reveal curtain
          if (_destinationWidget != null)
            Positioned.fill(
              child: _destinationWidget!,
            ),

          // Layer 1: Launch screen overlay (shakes on 100%, then lifts bottom-to-top with distorted wave)
          AnimatedBuilder(
            animation: Listenable.merge([
              _entryController,
              _fillController,
              _shakeController,
              _revealController,
            ]),
            builder: (context, _) {
              final progress = _fillAnimation.value;
              final shakeT = _shakeController.value;
              final revealT = _revealAnimation.value;

              // Subtle, crisp damped shake applied exclusively to the silhouette
              double dx = 0;
              double dy = 0;
              if (shakeT > 0 && shakeT < 1) {
                final envelope = math.sin(shakeT * math.pi);
                dx = math.sin(shakeT * 8 * math.pi) * 3.8 * envelope;
                dy = math.cos(shakeT * 10 * math.pi) * 1.4 * envelope;
              }

              return ClipPath(
                clipper: _BottomToTopDistortedClipper(progress: revealT),
                child: Container(
                  width: double.infinity,
                  height: double.infinity,
                  color: const Color(0xFF051424),
                  child: SafeArea(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxW = constraints.maxWidth;
                        final maxH = constraints.maxHeight;
                        final silhouetteHeight = (maxH * 0.27).clamp(150.0, 240.0);
                        final wordFontSize = (maxW * 0.058).clamp(18.0, 26.0);

                        return SizedBox(
                          width: double.infinity,
                          height: double.infinity,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: (maxW * 0.08).clamp(24.0, 48.0),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Spacer(flex: 5),

                                // Centerpiece: Full unclipped jumping silhouette (shakes subtly on 100%)
                                Opacity(
                                  opacity: _entryOpacity.value,
                                  child: Transform.translate(
                                    offset: Offset(dx, dy),
                                    child: Transform.scale(
                                      scale: _logoScale.value,
                                      child: _buildRisingSilhouette(progress, silhouetteHeight),
                                    ),
                                  ),
                                ),

                                const Spacer(flex: 4),

                                // Bottom (steady): Flowing white LIVEJOEDREAMZ
                                Opacity(
                                  opacity: _entryOpacity.value,
                                  child: _buildFlowingWordmark(progress, wordFontSize),
                                ),

                                SizedBox(height: (maxH * 0.065).clamp(36.0, 60.0)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Clips the dark launch screen from bottom to top using an organic, distorted wave edge.
class _BottomToTopDistortedClipper extends CustomClipper<Path> {
  final double progress;

  _BottomToTopDistortedClipper({required this.progress});

  @override
  Path getClip(Size size) {
    final path = Path();
    if (progress <= 0.0) {
      path.addRect(Rect.fromLTWH(0, 0, size.width, size.height));
      return path;
    }
    if (progress >= 1.0) {
      return path;
    }

    // Wave amplitude swells strongly in mid-transition, flattens at start/end
    final waveStrength = math.sin(progress * math.pi);
    final maxAmp = size.height * 0.14 * waveStrength;

    // Base curtain edge rises from slightly below bottom to above top so full wave clears screen
    final baseY = size.height * (1.0 - progress * 1.24) + (maxAmp * 0.6);

    path.moveTo(0, 0);
    path.lineTo(size.width, 0);

    // Sample distorted asymmetric multi-frequency wave from right to left along the rising edge
    const steps = 36;
    for (int i = steps; i >= 0; i--) {
      final t = i / steps; // 1.0 -> 0.0
      final x = size.width * t;
      final wave1 = math.sin((t * 2.4 + progress * 2.2) * math.pi) * maxAmp * 0.72;
      final wave2 = math.cos((t * 4.5 - progress * 3.4) * math.pi) * maxAmp * 0.38;
      final arch = math.sin(t * math.pi) * (maxAmp * 0.55);
      final y = (baseY + wave1 + wave2 - arch).clamp(-40.0, size.height + 40.0);
      path.lineTo(x, y);
    }

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _BottomToTopDistortedClipper oldClipper) {
    return oldClipper.progress != progress;
  }
}
