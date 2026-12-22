import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/core/route/app_routes.dart';
import 'package:dream_community_app/features/auth/services/auth_service.dart';
import 'package:dream_community_app/core/widgets/dream_toast.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> with TickerProviderStateMixin {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _nameFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _isCheckingEmail = false;
  bool _isButtonPressed = false;

  String? _nameError;
  String? _emailError;
  String? _emailExistsError;
  String? _passwordError;
  String? _confirmPasswordError;

  // Motion Layer 1: Staggered entrance cascade (860ms)
  late final AnimationController _entryController;
  // Motion Layer 2: Interactive validation error shake (340ms)
  late final AnimationController _errorShakeController;
  // Motion Layer 3: Subtle living ambient radial aura (16s loop)
  late final AnimationController _ambientController;

  static const Color _canvasBg = Color(0xFF051424);
  static const Color _inputBg = Color(0xFF0A1624);
  static const Color _mutedText = Color(0xFF7B91A8);
  static const Color _cyan = Color(0xFF00DBE9);

  final _authService = AuthService();

  @override
  void initState() {
    super.initState();

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 860),
    );
    _errorShakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();

    _nameFocusNode.addListener(() {
      if (mounted) setState(() {});
    });
    _emailFocusNode.addListener(() {
      if (!_emailFocusNode.hasFocus) {
        _validateEmailAvailability();
      }
      if (mounted) setState(() {});
    });
    _passwordFocusNode.addListener(() {
      if (mounted) setState(() {});
    });
    _confirmPasswordFocusNode.addListener(() {
      if (mounted) setState(() {});
    });

    _entryController.forward();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocusNode.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    _entryController.dispose();
    _errorShakeController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  Future<void> _validateEmailAvailability() async {
    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      if (mounted) setState(() => _emailExistsError = null);
      return;
    }

    if (mounted) {
      setState(() {
        _isCheckingEmail = true;
        _emailExistsError = null;
      });
    }

    try {
      final exists = await _authService.checkEmailExists(email);
      if (mounted) {
        setState(() {
          _isCheckingEmail = false;
          _emailExistsError = exists ? 'This email is already registered' : null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isCheckingEmail = false);
      }
    }
  }

  void _triggerErrorShake() {
    HapticFeedback.mediumImpact();
    _errorShakeController.forward(from: 0.0);
  }

  bool _validate() {
    bool valid = true;
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final pass = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    setState(() {
      if (name.isEmpty) {
        _nameError = 'Please enter your full name';
        valid = false;
      } else {
        _nameError = null;
      }

      if (email.isEmpty) {
        _emailError = 'Please enter your email';
        valid = false;
      } else if (!RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,6}$').hasMatch(email)) {
        _emailError = 'Please enter a valid email address';
        valid = false;
      } else if (_emailExistsError != null) {
        _emailError = _emailExistsError;
        valid = false;
      } else {
        _emailError = null;
      }

      if (pass.length < 6) {
        _passwordError = 'Password must be at least 6 characters';
        valid = false;
      } else {
        _passwordError = null;
      }

      if (confirm.isEmpty) {
        _confirmPasswordError = 'Please confirm your password';
        valid = false;
      } else if (pass != confirm) {
        _confirmPasswordError = 'Passwords do not match';
        valid = false;
      } else {
        _confirmPasswordError = null;
      }
    });

    return valid;
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();
    if (!_validate()) {
      _triggerErrorShake();
      final firstErr = _nameError ?? _emailError ?? _passwordError ?? _confirmPasswordError;
      if (firstErr != null) DreamToast.error(context, firstErr);
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isLoading = true);

    try {
      final result = await _authService.register(
        _nameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (result.isSuccess) {
        DreamToast.success(context, 'Free account activated successfully!');
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      } else {
        _triggerErrorShake();
        DreamToast.error(context, result.error ?? 'Registration failed');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        _triggerErrorShake();
        DreamToast.error(context, 'An unexpected error occurred');
      }
    }
  }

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
    final effectiveEmailError = _emailError ?? _emailExistsError;
    final isEmailValidAvailable = !_emailFocusNode.hasFocus &&
        !_isCheckingEmail &&
        effectiveEmailError == null &&
        _emailController.text.isNotEmpty &&
        _emailController.text.contains('@') &&
        _emailController.text.contains('.');

    return Scaffold(
      backgroundColor: _canvasBg,
      body: Stack(
        children: [
          // Motion Layer 3: Subtle living upward ocean water currents & rising bubbles
          AnimatedBuilder(
            animation: _ambientController,
            builder: (context, _) {
              return Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RisingOceanWaterPainter(
                      progress: _ambientController.value,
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
                          const SizedBox(height: 16),

                          // Top Bar: Minimalist Bare Left Arrow
                          _staggerReveal(
                            start: 0.0,
                            end: 0.30,
                            slideY: 10,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (details) {
                                HapticFeedback.selectionClick();
                                AppRoutes.setOceanReverseOrigin(details.globalPosition);
                                Navigator.pop(context);
                              },
                              child: const Padding(
                                padding: EdgeInsets.fromLTRB(0, 8, 16, 8),
                                child: Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          // Editorial Left-Aligned Headline
                          _staggerReveal(
                            start: 0.10,
                            end: 0.42,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Create account',
                                  style: AppColors.soraBold(28).copyWith(
                                    color: Colors.white,
                                    letterSpacing: -0.6,
                                    height: 1.12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Start your D.R.E.A.M journey for free.',
                                  style: AppColors.geistMedium(13.5).copyWith(
                                    color: _mutedText,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 26),

                          // Full Name
                          _staggerReveal(
                            start: 0.18,
                            end: 0.52,
                            child: _shakeOnError(
                              hasError: _nameError != null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('FULL NAME', isFocused: _nameFocusNode.hasFocus),
                                  const SizedBox(height: 8),
                                  _buildInput(
                                    controller: _nameController,
                                    focusNode: _nameFocusNode,
                                    hint: 'Your full name',
                                    icon: Icons.person_outline_rounded,
                                    error: _nameError,
                                    textInputAction: TextInputAction.next,
                                    onSubmitted: (_) => _emailFocusNode.requestFocus(),
                                    onChanged: (_) {
                                      if (_nameError != null) setState(() => _nameError = null);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Email Address (with live availability check)
                          _staggerReveal(
                            start: 0.28,
                            end: 0.62,
                            child: _shakeOnError(
                              hasError: effectiveEmailError != null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('EMAIL', isFocused: _emailFocusNode.hasFocus),
                                  const SizedBox(height: 8),
                                  _buildInput(
                                    controller: _emailController,
                                    focusNode: _emailFocusNode,
                                    hint: 'you@email.com',
                                    icon: Icons.mail_outline_rounded,
                                    error: effectiveEmailError,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                                    onChanged: (_) {
                                      if (_emailError != null || _emailExistsError != null) {
                                        setState(() {
                                          _emailError = null;
                                          _emailExistsError = null;
                                        });
                                      }
                                    },
                                    trailing: _isCheckingEmail
                                        ? const Padding(
                                            padding: EdgeInsets.all(14),
                                            child: SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: _cyan,
                                              ),
                                            ),
                                          )
                                        : isEmailValidAvailable
                                            ? const Icon(
                                                Icons.check_circle_rounded,
                                                color: AppColors.success,
                                                size: 19,
                                              )
                                            : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Password
                          _staggerReveal(
                            start: 0.38,
                            end: 0.72,
                            child: _shakeOnError(
                              hasError: _passwordError != null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('PASSWORD', isFocused: _passwordFocusNode.hasFocus),
                                  const SizedBox(height: 8),
                                  _buildInput(
                                    controller: _passwordController,
                                    focusNode: _passwordFocusNode,
                                    hint: 'At least 6 characters',
                                    icon: Icons.lock_outline_rounded,
                                    error: _passwordError,
                                    obscure: true,
                                    obscureState: _obscurePassword,
                                    onToggleObscure: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _obscurePassword = !_obscurePassword);
                                    },
                                    textInputAction: TextInputAction.next,
                                    onSubmitted: (_) => _confirmPasswordFocusNode.requestFocus(),
                                    onChanged: (_) => setState(() => _passwordError = null),
                                  ),
                                  if (_passwordFocusNode.hasFocus || _passwordController.text.isNotEmpty)
                                    _buildRequirementHint(
                                      satisfied: _passwordController.text.length >= 6,
                                      label: 'Minimum 6 characters',
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Confirm Password
                          _staggerReveal(
                            start: 0.48,
                            end: 0.82,
                            child: _shakeOnError(
                              hasError: _confirmPasswordError != null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel(
                                    'CONFIRM PASSWORD',
                                    isFocused: _confirmPasswordFocusNode.hasFocus,
                                  ),
                                  const SizedBox(height: 8),
                                  _buildInput(
                                    controller: _confirmPasswordController,
                                    focusNode: _confirmPasswordFocusNode,
                                    hint: 'Re-enter password',
                                    icon: Icons.lock_outline_rounded,
                                    error: _confirmPasswordError,
                                    obscure: true,
                                    obscureState: _obscureConfirmPassword,
                                    onToggleObscure: () {
                                      HapticFeedback.selectionClick();
                                      setState(
                                        () => _obscureConfirmPassword = !_obscureConfirmPassword,
                                      );
                                    },
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) {
                                      if (!_isLoading) _handleRegister();
                                    },
                                    onChanged: (_) => setState(() => _confirmPasswordError = null),
                                  ),
                                  if (_confirmPasswordController.text.isNotEmpty)
                                    _buildRequirementHint(
                                      satisfied: _passwordController.text ==
                                          _confirmPasswordController.text,
                                      label: _passwordController.text ==
                                              _confirmPasswordController.text
                                          ? 'Passwords match'
                                          : 'Passwords do not match',
                                      isError: _passwordController.text !=
                                          _confirmPasswordController.text,
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),

                          // Tactile Press-Physics Dominant CTA
                          _staggerReveal(
                            start: 0.56,
                            end: 0.90,
                            child: GestureDetector(
                              onTapDown: _isLoading
                                  ? null
                                  : (_) => setState(() => _isButtonPressed = true),
                              onTapUp: _isLoading
                                  ? null
                                  : (_) {
                                      setState(() => _isButtonPressed = false);
                                      _handleRegister();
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
                                                  'Create account',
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
                          ),

                          const Spacer(),

                          // Calm Pinned Footer
                          _staggerReveal(
                            start: 0.66,
                            end: 1.0,
                            slideY: 10,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 24, bottom: 18),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Already have an account? ',
                                    style: AppColors.geistMedium(13).copyWith(
                                      color: _mutedText,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      Navigator.pop(context);
                                    },
                                    behavior: HitTestBehavior.opaque,
                                    child: Text(
                                      'Sign in',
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

  Widget _buildRequirementHint({
    required bool satisfied,
    required String label,
    bool isError = false,
  }) {
    final color = satisfied
        ? AppColors.success
        : (isError ? const Color(0xFFFF6B6B) : _mutedText);
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 6),
      child: Row(
        children: [
          Icon(
            satisfied
                ? Icons.check_circle_rounded
                : (isError ? Icons.error_outline_rounded : Icons.circle_outlined),
            size: 13,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppColors.geistMedium(11.5).copyWith(color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required IconData icon,
    String? error,
    bool obscure = false,
    bool obscureState = true,
    VoidCallback? onToggleObscure,
    Widget? trailing,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
    ValueChanged<String>? onChanged,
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
              onChanged: onChanged,
              obscureText: obscure && obscureState,
              style: AppColors.geistMedium(14.5).copyWith(color: Colors.white),
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: AppColors.geistMedium(14.5).copyWith(
                  color: _mutedText.withValues(alpha: 0.55),
                ),
                prefixIcon: AnimatedScale(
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
                ),
                suffixIcon: obscure
                    ? IconButton(
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          transitionBuilder: (child, anim) => ScaleTransition(
                            scale: anim,
                            child: FadeTransition(opacity: anim, child: child),
                          ),
                          child: Icon(
                            obscureState
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            key: ValueKey(obscureState),
                            color: isFocused ? _cyan.withValues(alpha: 0.8) : _mutedText,
                            size: 19,
                          ),
                        ),
                        onPressed: onToggleObscure,
                      )
                    : trailing,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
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

/// Calm, minimalist upward-flowing ocean water ribbons & delicate rising bubbles
/// for the Create Account screen background (pure GPU CustomPainter, low opacity).
class _RisingOceanWaterPainter extends CustomPainter {
  final double progress;

  _RisingOceanWaterPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 2 * math.pi;

    // 1. Subtle deep-ocean upward glow from bottom
    final bottomGlow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          const Color(0xFF00DBE9).withValues(alpha: 0.06),
          const Color(0xFF00DBE9).withValues(alpha: 0.015),
          Colors.transparent,
        ],
        stops: const [0.0, 0.42, 0.85],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bottomGlow);

    // 2. Two gentle translucent water wave ribbons drifting upward continuously
    for (int layer = 0; layer < 2; layer++) {
      final offsetCycle = (progress + layer * 0.5) % 1.0;
      final baseY = size.height * (1.08 - offsetCycle * 1.18);
      final fade = math.sin(offsetCycle * math.pi).clamp(0.0, 1.0);
      final amp = 14.0 + layer * 6.0;

      final path = Path();
      const steps = 32;
      for (int i = 0; i <= steps; i++) {
        final nx = i / steps;
        final x = size.width * nx;
        final y = baseY +
            math.sin((nx * 2.2 + t * (layer == 0 ? 0.5 : -0.4)) * math.pi) * amp;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }

      final wavePaint = Paint()
        ..color = const Color(0xFF00DBE9).withValues(alpha: 0.075 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, wavePaint);
    }

    // 3. Delicate micro water bubbles rising upward smoothly
    const bubbleSeeds = [
      (0.14, 0.05, 2.2),
      (0.28, 0.35, 3.0),
      (0.46, 0.72, 1.8),
      (0.63, 0.18, 2.6),
      (0.79, 0.54, 2.0),
      (0.88, 0.84, 2.8),
      (0.37, 0.91, 1.6),
      (0.71, 0.41, 2.4),
    ];

    for (final (bx, phaseOffset, radius) in bubbleSeeds) {
      final rise = (progress + phaseOffset) % 1.0;
      final y = size.height * (1.05 - rise * 1.10);
      final swayX = math.sin((rise * 3.0 + phaseOffset * 6.0) * math.pi) * 8.0;
      final x = size.width * bx + swayX;
      final alpha = math.sin(rise * math.pi).clamp(0.0, 1.0) * 0.18;

      final fillPaint = Paint()
        ..color = const Color(0xFF00DBE9).withValues(alpha: alpha * 0.45)
        ..style = PaintingStyle.fill;
      final rimPaint = Paint()
        ..color = const Color(0xFFA5F8FF).withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;

      canvas.drawCircle(Offset(x, y), radius, fillPaint);
      canvas.drawCircle(Offset(x, y), radius, rimPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RisingOceanWaterPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
