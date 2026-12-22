import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:dream_community_app/shared/widgets/minimalist_screen_loader.dart';

class AppRoutes {
  /// Global navigator key for system-level routing (401 token expiration, deep linking)
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  // Navigation transitions
  static Route<dynamic> minimalistTransition(Widget page) {
    return MinimalistPageRoute(page: page);
  }

  static Route<dynamic> fadeTransition(Widget page) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInOut,
        );
        return FadeTransition(
          opacity: curved,
          child: child,
        );
      },
    );
  }

  static Route<dynamic> slideTransition(Widget page, {Offset begin = const Offset(1.0, 0.0)}) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final slide = Tween<Offset>(
          begin: begin,
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        ));
        final fade = Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.5),
        ));
        return SlideTransition(
          position: slide,
          child: FadeTransition(
            opacity: fade,
            child: child,
          ),
        );
      },
    );
  }

  static Route<dynamic> scaleTransition(Widget page) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final scale = Tween<double>(
          begin: 0.8,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        ));
        final fade = Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.5),
        ));
        return ScaleTransition(
          scale: scale,
          child: FadeTransition(
            opacity: fade,
            child: child,
          ),
        );
      },
    );
  }

  static Route<dynamic> slideFromBottom(Widget page) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final slide = Tween<Offset>(
          begin: const Offset(0.0, 0.3),
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        ));
        final fade = Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.4),
        ));
        return SlideTransition(
          position: slide,
          child: FadeTransition(
            opacity: fade,
            child: child,
          ),
        );
      },
    );
  }

  static Offset? _reverseOceanOrigin;

  /// Records the exact tap position (e.g. back arrow icon) for the reverse ocean wave pop transition.
  static void setOceanReverseOrigin(Offset origin) {
    _reverseOceanOrigin = origin;
  }

  /// Dual-direction Ocean Wave transition:
  /// - Forward (push): Ocean wave blooms UPWARDS from exact [origin] (e.g. "Create account" tap).
  /// - Reverse (pop): Ocean wave blooms DOWNWARDS from exact back arrow icon tap origin.
  static Route<dynamic> oceanWaveTransition(
    Widget page, {
    Offset? origin,
  }) {
    _reverseOceanOrigin = null;
    return PageRouteBuilder(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 840),
      reverseTransitionDuration: const Duration(milliseconds: 820),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final isReversing = animation.status == AnimationStatus.reverse;
        final topPadding = MediaQuery.paddingOf(context).top;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInOutCubic,
          reverseCurve: Curves.easeInOutCubic,
        );

        return AnimatedBuilder(
          animation: curved,
          child: child,
          builder: (context, c) {
            final t = curved.value;
            if (t <= 0.0) return const SizedBox.shrink();
            if (t >= 1.0) return c!;

            final progress = isReversing ? (1.0 - t) : t;
            final activeOrigin = isReversing
                ? (_reverseOceanOrigin ?? Offset(36.0, topPadding + 34.0))
                : origin;

            return Stack(
              fit: StackFit.expand,
              children: [
                ClipPath(
                  clipper: _OceanWaveClipper(
                    progress: progress,
                    isForward: !isReversing,
                    origin: activeOrigin,
                  ),
                  child: c,
                ),
                IgnorePointer(
                  child: CustomPaint(
                    painter: _OceanWaveCrestPainter(
                      progress: progress,
                      isForward: !isReversing,
                      origin: activeOrigin,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Builds the wavy organic ocean radial-ripple path expanding from [center].
/// - Forward ([isForward] == true): biased UPWARDS from "Create account".
/// - Reverse ([isForward] == false): biased DOWNWARDS from the top-left back icon.
Path _buildOceanBloomPath({
  required Size size,
  required double progress,
  required Offset center,
  required bool isForward,
}) {
  final dx = math.max(center.dx, size.width - center.dx);
  final dy = math.max(center.dy, size.height - center.dy);
  final maxR = math.sqrt(dx * dx + dy * dy) * 1.22;

  final radius = maxR * progress;
  final waveStrength = math.sin(progress * math.pi);
  final waveAmp = 24.0 * waveStrength;

  final path = Path();
  const segments = 64;
  for (int i = 0; i <= segments; i++) {
    final theta = (i / segments) * 2 * math.pi;
    // Forward surges slightly upwards (sin < 0); reverse cascades slightly downwards (sin > 0)
    final directionalBoost = isForward
        ? (math.sin(theta) < 0 ? 1.12 : 0.92)
        : (math.sin(theta) > 0 ? 1.12 : 0.92);
    final phaseDir = isForward ? 1.0 : -1.0;
    final ripple1 = math.sin(theta * 5.0 + progress * 5.5 * phaseDir) * waveAmp * 0.65;
    final ripple2 = math.cos(theta * 9.0 - progress * 4.5 * phaseDir) * waveAmp * 0.35;
    final r = (radius * directionalBoost + ripple1 + ripple2).clamp(0.0, maxR * 1.35);
    final x = center.dx + math.cos(theta) * r;
    final y = center.dy + math.sin(theta) * r;
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  path.close();
  return path;
}

class _OceanWaveClipper extends CustomClipper<Path> {
  final double progress;
  final bool isForward;
  final Offset? origin;

  _OceanWaveClipper({
    required this.progress,
    required this.isForward,
    this.origin,
  });

  @override
  Path getClip(Size size) {
    final center = origin ??
        (isForward
            ? Offset(size.width * 0.62, size.height * 0.92)
            : const Offset(36.0, 74.0));

    final bloomPath = _buildOceanBloomPath(
      size: size,
      progress: progress,
      center: center,
      isForward: isForward,
    );

    if (isForward) {
      // Forward: reveals Create Account inside the expanding upward ocean wave
      return bloomPath;
    }

    // Reverse: cuts out an expanding downward ocean wave starting right at the back arrow icon,
    // uncovering the Login screen underneath from that exact point!
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(bloomPath, Offset.zero);
  }

  @override
  bool shouldReclip(covariant _OceanWaveClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.isForward != isForward ||
        oldClipper.origin != origin;
  }
}

class _OceanWaveCrestPainter extends CustomPainter {
  final double progress;
  final bool isForward;
  final Offset? origin;

  _OceanWaveCrestPainter({
    required this.progress,
    required this.isForward,
    this.origin,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strength = math.sin(progress * math.pi);
    if (strength <= 0.01) return;

    final center = origin ??
        (isForward
            ? Offset(size.width * 0.62, size.height * 0.92)
            : const Offset(36.0, 74.0));

    final crestPath = _buildOceanBloomPath(
      size: size,
      progress: progress,
      center: center,
      isForward: isForward,
    );
    final secondaryPath = progress > 0.06
        ? _buildOceanBloomPath(
            size: size,
            progress: (progress - 0.05).clamp(0.0, 1.0),
            center: center,
            isForward: isForward,
          )
        : null;

    // Richer translucent ocean shimmer aura along the moving wave
    final glowPaint = Paint()
      ..color = const Color(0xFF00DBE9).withValues(alpha: 0.42 * strength)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawPath(crestPath, glowPaint);

    // Secondary trailing water current ribbon
    if (secondaryPath != null) {
      final subPaint = Paint()
        ..color = const Color(0xFF00DBE9).withValues(alpha: 0.32 * strength)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(secondaryPath, subPaint);
    }

    // Crisp luminous cyan-white ocean foam crest line
    final foamPaint = Paint()
      ..color = const Color(0xFFC2FBFF).withValues(alpha: 0.88 * strength)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(crestPath, foamPaint);
  }

  @override
  bool shouldRepaint(covariant _OceanWaveCrestPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isForward != isForward ||
        oldDelegate.origin != origin;
  }
}
