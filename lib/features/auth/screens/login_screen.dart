import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dream_community_app/core/route/app_routes.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/api/api_endpoints.dart';
import 'package:dream_community_app/core/api/dio_client.dart';
import 'package:dream_community_app/features/auth/screens/register_screen.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/features/home/screens/community_hub_screen.dart';
import 'package:dream_community_app/features/admin/screens/admin_dashboard_screen.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';
import 'package:dream_community_app/core/services/pending_approval_sync_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _rememberMe = false;
  bool _isButtonPressed = false;

  String? _emailError;
  String? _passwordError;

  // Motion Layer 1: Staggered entrance cascade (Premium personality, 820ms)
  late final AnimationController _entryController;
  // Motion Layer 2a: Interactive validation error shake (340ms, 3 oscillations)
  late final AnimationController _errorShakeController;
  // Motion Layer 2b: Interactive silhouette tap hop (360ms spring)
  late final AnimationController _logoHopController;
  // Motion Layer 3: Subtle living ambient radial aura (16s seamless loop)
  late final AnimationController _ambientController;

  static const Color _canvasBg = Color(0xFF051424);
  static const Color _inputBg = Color(0xFF0A1624);
  static const Color _mutedText = Color(0xFF7B91A8);
  static const Color _cyan = Color(0xFF00DBE9);

  @override
  void initState() {
    super.initState();

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    );

    _errorShakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );

    _logoHopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();

    _emailFocus.addListener(() {
      if (mounted) setState(() {});
    });
    _passwordFocus.addListener(() {
      if (mounted) setState(() {});
    });

    _loadRememberedEmail();
    _entryController.forward();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _entryController.dispose();
    _errorShakeController.dispose();
    _logoHopController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  Future<void> _loadRememberedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString('remembered_email');
    if (savedEmail != null && savedEmail.isNotEmpty && mounted) {
      setState(() {
        _rememberMe = true;
        _emailController.text = savedEmail;
      });
    }
  }

  Future<void> _saveRememberedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setString('remembered_email', _emailController.text.trim());
    } else {
      await prefs.remove('remembered_email');
    }
  }

  bool _validate() {
    bool valid = true;
    final email = _emailController.text.trim();
    final pass = _passwordController.text;

    setState(() {
      if (email.isEmpty) {
        _emailError = 'Email is required';
        valid = false;
      } else if (!RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,6}$').hasMatch(email)) {
        _emailError = 'Invalid email format';
        valid = false;
      } else {
        _emailError = null;
      }

      if (pass.isEmpty) {
        _passwordError = 'Password is required';
        valid = false;
      } else {
        _passwordError = null;
      }
    });
    return valid;
  }

  void _triggerErrorShake() {
    HapticFeedback.mediumImpact();
    _errorShakeController.forward(from: 0.0);
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_validate()) {
      _triggerErrorShake();
      final firstError = _emailError ?? _passwordError ?? 'Please check your credentials';
      AppToast.show(context, firstError, type: ToastType.error);
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isLoading = true);

    final result = await AuthService().login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.isSuccess) {
      await _saveRememberedEmail();
      PendingApprovalSyncService.instance.checkAndResumePending();
      if (!mounted) return;
      AppToast.show(context, 'Welcome back, ${result.user!.name}!', type: ToastType.success);
      if (result.user?.isAdmin == true) {
        Navigator.of(context).pushReplacement(
          AppRoutes.minimalistTransition(const AdminDashboardScreen()),
        );
      } else {
        Navigator.of(context).pushReplacement(
          AppRoutes.minimalistTransition(const CommunityHubScreen(initialIndex: 0)),
        );
      }
    } else {
      _triggerErrorShake();
      AppToast.show(context, result.error ?? 'Login failed', type: ToastType.error);
    }
  }

  void _showForgotPasswordSheet() {
    HapticFeedback.selectionClick();
    final resetEmailController = TextEditingController(text: _emailController.text.trim());
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 320),
        reverseDuration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          final safeBottom = MediaQuery.of(ctx).padding.bottom;

          return Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottomInset + safeBottom),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1626),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Reset password',
                        style: AppColors.soraBold(19).copyWith(color: Colors.white),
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
                        child: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Enter your email and we will send a password reset link.',
                  style: AppColors.geistMedium(13).copyWith(color: _mutedText, height: 1.45),
                ),
                const SizedBox(height: 20),
                Text(
                  'EMAIL',
                  style: AppColors.geistBold(10.5).copyWith(
                    color: _mutedText,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: _canvasBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: TextField(
                    controller: resetEmailController,
                    keyboardType: TextInputType.emailAddress,
                    style: AppColors.geistMedium(14).copyWith(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'you@email.com',
                      hintStyle: AppColors.geistMedium(14).copyWith(
                        color: _mutedText.withValues(alpha: 0.55),
                      ),
                      prefixIcon: const Icon(Icons.mail_outline_rounded, color: _mutedText, size: 19),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: isSubmitting
                      ? null
                      : () async {
                          final email = resetEmailController.text.trim();
                          if (email.isEmpty || !email.contains('@')) {
                            AppToast.show(ctx, 'Please enter a valid email.', type: ToastType.error);
                            return;
                          }
                          setSheetState(() => isSubmitting = true);
                          try {
                            final response = await DioClient().dio.post(
                              ApiEndpoints.forgotPassword,
                              data: {'email': email},
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) {
                              AppToast.show(
                                context,
                                response.data['message'] ?? 'Reset link sent!',
                                type: ToastType.success,
                              );
                            }
                          } catch (_) {
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) {
                              AppToast.show(
                                context,
                                'Something went wrong. Please try again.',
                                type: ToastType.error,
                              );
                            }
                          }
                        },
                  child: Container(
                    width: double.infinity,
                    height: 50,
                    decoration: BoxDecoration(
                      color: isSubmitting ? _cyan.withValues(alpha: 0.5) : _cyan,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _canvasBg,
                              ),
                            )
                          : Text(
                              'Send reset link',
                              style: AppColors.soraBold(14).copyWith(color: _canvasBg),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Choreographed staggered reveal helper (GPU opacity + translateY)
  Widget _staggerReveal({
    required double start,
    required double end,
    required Widget child,
    double slideY = 16.0,
  }) {
    final anim = CurvedAnimation(
      parent: _entryController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (context, c) {
        final t = anim.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, slideY * (1.0 - t)),
            child: c,
          ),
        );
      },
    );
  }

  /// Damped horizontal shake wrapper for interactive validation feedback
  Widget _shakeOnError({required bool hasError, required Widget child}) {
    return AnimatedBuilder(
      animation: _errorShakeController,
      child: child,
      builder: (context, c) {
        final t = _errorShakeController.value;
        double dx = 0;
        if (hasError && t > 0 && t < 1) {
          final decay = 1.0 - t;
          dx = math.sin(t * 3 * 2 * math.pi) * 7.5 * decay;
        }
        return Transform.translate(offset: Offset(dx, 0), child: c);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _canvasBg,
      body: Stack(
        children: [
          // Motion Layer 3: Calm slow-drifting ambient atmosphere (16s sine loop, GPU-only)
          AnimatedBuilder(
            animation: _ambientController,
            builder: (context, _) {
              final angle = _ambientController.value * 2 * math.pi;
              final driftX = -0.35 + math.sin(angle) * 0.22;
              final driftY = -0.82 + math.cos(angle) * 0.12;
              final pulseAlpha = 0.045 + (math.sin(angle * 2) * 0.015);
              return Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(driftX, driftY),
                        radius: 1.15,
                        colors: [
                          _cyan.withValues(alpha: pulseAlpha),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 22),

                          // Top-left standalone jumping silhouette (interactive tap hop, zero wordmark clutter)
                          _staggerReveal(
                            start: 0.0,
                            end: 0.36,
                            slideY: 12,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                _logoHopController.forward(from: 0.0);
                              },
                              child: AnimatedBuilder(
                                animation: _logoHopController,
                                builder: (context, child) {
                                  final t = _logoHopController.value;
                                  final hopY = t > 0 && t < 1
                                      ? -10.0 * math.sin(t * math.pi)
                                      : 0.0;
                                  final hopScale = t > 0 && t < 1
                                      ? 1.0 + 0.09 * math.sin(t * math.pi)
                                      : 1.0;
                                  return Transform.translate(
                                    offset: Offset(0, hopY),
                                    child: Transform.scale(
                                      scale: hopScale,
                                      child: child,
                                    ),
                                  );
                                },
                                child: Image.asset(
                                  'assets/images/joe_silhouette_white.png',
                                  height: 44,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),

                          const Spacer(flex: 2),

                          // Editorial Left-Aligned Headline
                          _staggerReveal(
                            start: 0.12,
                            end: 0.48,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sign in',
                                  style: AppColors.soraBold(30).copyWith(
                                    color: Colors.white,
                                    letterSpacing: -0.6,
                                    height: 1.12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Continue to your D.R.E.A.M space.',
                                  style: AppColors.geistMedium(14).copyWith(
                                    color: _mutedText,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),

                          // Email Field (staggered entrance + interactive focus lift + error shake)
                          _staggerReveal(
                            start: 0.24,
                            end: 0.60,
                            child: _shakeOnError(
                              hasError: _emailError != null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('EMAIL', isFocused: _emailFocus.hasFocus),
                                  const SizedBox(height: 8),
                                  _buildInput(
                                    controller: _emailController,
                                    focusNode: _emailFocus,
                                    hint: 'you@email.com',
                                    icon: Icons.mail_outline_rounded,
                                    error: _emailError,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    onSubmitted: (_) => _passwordFocus.requestFocus(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Password Field
                          _staggerReveal(
                            start: 0.36,
                            end: 0.72,
                            child: _shakeOnError(
                              hasError: _passwordError != null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildLabel('PASSWORD', isFocused: _passwordFocus.hasFocus),
                                      GestureDetector(
                                        onTap: _showForgotPasswordSheet,
                                        behavior: HitTestBehavior.opaque,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                                          child: Text(
                                            'Forgot?',
                                            style: AppColors.geistMedium(12.5).copyWith(
                                              color: _cyan,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _buildInput(
                                    controller: _passwordController,
                                    focusNode: _passwordFocus,
                                    hint: '••••••••',
                                    icon: null,
                                    error: _passwordError,
                                    obscure: true,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) {
                                      if (!_isLoading) _login();
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Remember Me + Interactive Tactile CTA Button
                          _staggerReveal(
                            start: 0.48,
                            end: 0.86,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _rememberMe = !_rememberMe);
                                  },
                                  behavior: HitTestBehavior.opaque,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: Checkbox(
                                          value: _rememberMe,
                                          onChanged: (v) {
                                            HapticFeedback.selectionClick();
                                            setState(() => _rememberMe = v ?? false);
                                          },
                                          activeColor: _cyan,
                                          checkColor: _canvasBg,
                                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          side: BorderSide(
                                            color: Colors.white.withValues(alpha: 0.22),
                                            width: 1.2,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Remember me',
                                        style: AppColors.geistMedium(13).copyWith(
                                          color: _mutedText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 28),

                                // Tactile Press-Physics Dominant CTA (scale 0.97 + arrow slide + haptic)
                                GestureDetector(
                                  onTapDown: _isLoading
                                      ? null
                                      : (_) => setState(() => _isButtonPressed = true),
                                  onTapUp: _isLoading
                                      ? null
                                      : (_) {
                                          setState(() => _isButtonPressed = false);
                                          _login();
                                        },
                                  onTapCancel: () {
                                    if (_isButtonPressed) {
                                      setState(() => _isButtonPressed = false);
                                    }
                                  },
                                  behavior: HitTestBehavior.opaque,
                                  child: AnimatedScale(
                                    scale: _isButtonPressed ? 0.97 : 1.0,
                                    duration: const Duration(milliseconds: 130),
                                    curve: Curves.easeOutCubic,
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 160),
                                      width: double.infinity,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        color: _isLoading
                                            ? _cyan.withValues(alpha: 0.65)
                                            : (_isButtonPressed
                                                ? const Color(0xFF00C4D1)
                                                : _cyan),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Center(
                                        child: AnimatedSwitcher(
                                          duration: const Duration(milliseconds: 200),
                                          child: _isLoading
                                              ? const SizedBox(
                                                  key: ValueKey('loading'),
                                                  width: 20,
                                                  height: 20,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2.2,
                                                    color: _canvasBg,
                                                  ),
                                                )
                                              : Row(
                                                  key: const ValueKey('idle'),
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      'Sign in',
                                                      style: AppColors.soraBold(14.5).copyWith(
                                                        color: _canvasBg,
                                                        letterSpacing: 0.2,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    AnimatedSlide(
                                                      offset: _isButtonPressed
                                                          ? const Offset(0.28, 0)
                                                          : Offset.zero,
                                                      duration: const Duration(milliseconds: 140),
                                                      curve: Curves.easeOutCubic,
                                                      child: const Icon(
                                                        Icons.arrow_forward_rounded,
                                                        size: 17,
                                                        color: _canvasBg,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const Spacer(flex: 3),

                          // Calm Pinned Footer
                          _staggerReveal(
                            start: 0.62,
                            end: 1.0,
                            slideY: 10,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 24, bottom: 18),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'New here? ',
                                    style: AppColors.geistMedium(13).copyWith(
                                      color: _mutedText,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTapUp: (details) {
                                      HapticFeedback.selectionClick();
                                      Navigator.push(
                                        context,
                                        AppRoutes.oceanWaveTransition(
                                          const RegisterScreen(),
                                          origin: details.globalPosition,
                                        ),
                                      );
                                    },
                                    behavior: HitTestBehavior.opaque,
                                    child: Text(
                                      'Create account',
                                      style: AppColors.geistBold(13).copyWith(
                                        color: _cyan,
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
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text, {bool isFocused = false}) {
    return AnimatedDefaultTextStyle(
      duration: const Duration(milliseconds: 180),
      style: AppColors.geistBold(10.5).copyWith(
        color: isFocused ? _cyan : _mutedText,
        letterSpacing: 1.3,
      ),
      child: Text(text),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    IconData? icon,
    String? error,
    bool obscure = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    final isFocused = focusNode.hasFocus;
    final borderColor = error != null
        ? const Color(0xFFFF5252).withValues(alpha: 0.8)
        : isFocused
            ? _cyan.withValues(alpha: 0.7)
            : Colors.white.withValues(alpha: 0.09);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedScale(
          scale: isFocused ? 1.01 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: isFocused ? const Color(0xFF0C1C2E) : _inputBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: borderColor,
                width: isFocused ? 1.25 : 1.0,
              ),
            ),
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              obscureText: obscure && _obscurePassword,
              style: AppColors.geistMedium(14.5).copyWith(color: Colors.white),
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) {
                if (error != null) {
                  setState(() {
                    if (controller == _emailController) {
                      _emailError = null;
                    } else {
                      _passwordError = null;
                    }
                  });
                }
              },
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: AppColors.geistMedium(14.5).copyWith(
                  color: _mutedText.withValues(alpha: 0.55),
                ),
                prefixIcon: icon != null
                    ? AnimatedScale(
                        scale: isFocused ? 1.12 : 1.0,
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          icon,
                          color: error != null
                              ? const Color(0xFFFF5252)
                              : (isFocused ? _cyan : _mutedText),
                          size: 19,
                        ),
                      )
                    : null,
                suffixIcon: obscure
                    ? IconButton(
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          transitionBuilder: (child, anim) => ScaleTransition(
                            scale: anim,
                            child: FadeTransition(opacity: anim, child: child),
                          ),
                          child: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            key: ValueKey(_obscurePassword),
                            color: isFocused ? _cyan.withValues(alpha: 0.8) : _mutedText,
                            size: 19,
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: icon != null ? 14 : 16,
                  vertical: 16,
                ),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 6),
            child: Text(
              error,
              style: AppColors.geistMedium(11.5).copyWith(
                color: const Color(0xFFFF6B6B),
              ),
            ),
          ),
      ],
    );
  }
}
