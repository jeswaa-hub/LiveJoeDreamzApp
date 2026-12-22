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

/// Kinetic App Launch Loading Screen for LiveJoeDreamz.
/// Sequence:
/// 1. Small realistic athletic silhouette (`run_1.png`..`run_5.png`) sprints in from the left.
/// 2. Plants and coils in takeoff crouch (`run_6.png`) at dead-center.
/// 3. Launches upward into the official jumping silhouette end pose (`joe_silhouette_white.png`),
///    suddenly scaling up to full hero size, then micro-shake + bottom-to-top liquid wave reveal.
class AppLaunchLoadingScreen extends StatefulWidget {
  const AppLaunchLoadingScreen({super.key});

  @override
  State<AppLaunchLoadingScreen> createState() => _AppLaunchLoadingScreenState();
}

class _AppLaunchLoadingScreenState extends State<AppLaunchLoadingScreen>
    with TickerProviderStateMixin {
  static const List<String> _runFrames = [
    'assets/images/runner/run_1.png',
    'assets/images/runner/run_2.png',
    'assets/images/runner/run_3.png',
    'assets/images/runner/run_4.png',
    'assets/images/runner/run_5.png',
  ];
  static const String _crouchFrame = 'assets/images/runner/run_6.png';
  static const String _jumpEndPose = 'assets/images/joe_silhouette_white.png';

  late final AnimationController _entryController;
  late final Animation<double> _entryOpacity;

  late final AnimationController _fillController;
  late final Animation<double> _fillAnimation;

  late final AnimationController _shakeController;
  late final AnimationController _revealController;
  late final Animation<double> _revealAnimation;

  Widget? _destinationWidget;
  Completer<void>? _authCheckCompleter;
  bool _precached = false;

  @override
  void initState() {
    super.initState();

    // 1. Quick clean fade-in
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _entryOpacity = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOut,
    );

    // 2. Main sequence: 0..58% small runner sprint -> 58..66% takeoff crouch -> 66..100% jump & sudden scale-up
    _fillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1850),
    );
    _fillAnimation = CurvedAnimation(
      parent: _fillController,
      curve: Curves.linear,
    );

    // 3. Subtle energetic micro-shake on the jumping silhouette once 100% loaded
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      for (final asset in [..._runFrames, _crouchFrame, _jumpEndPose]) {
        precacheImage(AssetImage(asset), context);
      }
    }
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
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    // Run -> Crouch -> Jump & Scale up into full jumping end pose
    await _fillController.forward();
    if (!mounted) return;

    if (_destinationWidget == null) {
      await _authCheckCompleter?.future;
    }
    if (!mounted) return;

    // Brief hold in the full-size jumping pose, then subtle shake & wave reveal
    await Future.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    await _shakeController.forward();
    if (!mounted) return;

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

  /// Small realistic running silhouette (`run_1`..`run_5`) -> takeoff crouch (`run_6`) ->
  /// explosive jump & sudden scale-up into `joe_silhouette_white.png` end pose.
  Widget _buildAnimatedSilhouetteStage(
    double rawT,
    double shakeDx,
    double shakeDy,
    double silhouetteHeight,
  ) {
    const double runEnd = 0.58;
    const double takeoffEnd = 0.66;
    final double runnerSize = silhouetteHeight * 0.54;
    final double groundY = silhouetteHeight * 0.22;

    if (rawT < takeoffEnd) {
      String frameAsset;
      double dx;
      double dy;

      if (rawT < runEnd) {
        final runT = (rawT / runEnd).clamp(0.0, 1.0);
        // Sprints in from left (-96px) to dead-center (0px)
        dx = -96.0 * (1.0 - Curves.easeOutCubic.transform(runT));
        // 3 full 5-frame sprint cycles (15 crisp stride frames)
        final frameIndex = (runT * 15.0).floor() % _runFrames.length;
        frameAsset = _runFrames[frameIndex];
        final strideBounce = -math.sin(runT * 6 * math.pi).abs() * 5.0;
        dy = groundY + strideBounce;
      } else {
        final crouchT = ((rawT - runEnd) / (takeoffEnd - runEnd)).clamp(0.0, 1.0);
        dx = 0.0;
        frameAsset = _crouchFrame;
        dy = groundY + (4.0 * Curves.easeInOut.transform(crouchT));
      }

      return SizedBox(
        height: silhouetteHeight,
        width: silhouetteHeight * 1.45,
        child: Center(
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: Image.asset(
              frameAsset,
              height: runnerSize,
              width: runnerSize,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        ),
      );
    }

    // Phase 3 (0.66 -> 1.00): Explosive jump + sudden scale-up into the official jumping end pose!
    final jumpT = ((rawT - takeoffEnd) / (1.0 - takeoffEnd)).clamp(0.0, 1.0);
    final scaleCurve = Curves.easeOutBack.transform(jumpT);
    final liftCurve = Curves.easeOutCubic.transform(jumpT);

    // Starts small (0.38x) right at takeoff and suddenly bursts up to full 1.0x hero size!
    final currentScale = 0.38 + (0.62 * scaleCurve);
    final leapArc = -22.0 * math.sin(jumpT * math.pi);
    final jumpDy = (groundY * (1.0 - liftCurve)) + leapArc;

    return SizedBox(
      height: silhouetteHeight,
      width: silhouetteHeight * 1.45,
      child: Center(
        child: Transform.translate(
          offset: Offset(shakeDx, jumpDy + shakeDy),
          child: Transform.scale(
            scale: currentScale,
            child: Image.asset(
              _jumpEndPose,
              height: silhouetteHeight,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        ),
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

          // Layer 1: Launch screen overlay
          AnimatedBuilder(
            animation: Listenable.merge([
              _entryController,
              _fillController,
              _shakeController,
              _revealController,
            ]),
            builder: (context, _) {
              final rawT = _fillAnimation.value;
              final wordProgress = Curves.easeInOutCubic.transform(rawT);
              final shakeT = _shakeController.value;
              final revealT = _revealAnimation.value;

              // Crisp damped shake once the jumping end pose hits 100%
              double shakeDx = 0;
              double shakeDy = 0;
              if (shakeT > 0 && shakeT < 1) {
                final envelope = math.sin(shakeT * math.pi);
                shakeDx = math.sin(shakeT * 8 * math.pi) * 3.8 * envelope;
                shakeDy = math.cos(shakeT * 10 * math.pi) * 1.4 * envelope;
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

                                // Centerpiece: Small realistic runner -> crouch -> explosive jump end pose
                                Opacity(
                                  opacity: _entryOpacity.value,
                                  child: _buildAnimatedSilhouetteStage(
                                    rawT,
                                    shakeDx,
                                    shakeDy,
                                    silhouetteHeight,
                                  ),
                                ),

                                const Spacer(flex: 4),

                                // Bottom: Flowing white LIVEJOEDREAMZ
                                Opacity(
                                  opacity: _entryOpacity.value,
                                  child: _buildFlowingWordmark(wordProgress, wordFontSize),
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
