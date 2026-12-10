import 'package:flutter/material.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../widgets/auth_background.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final AuthRepository? authRepository;

  const ForgotPasswordScreen({super.key, this.authRepository});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final AuthRepository _authRepository;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _authRepository = widget.authRepository ?? AuthRepositoryImpl();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _navigateToLogin() {
    final navigator = Navigator.of(context);
    var foundLogin = false;
    navigator.popUntil((route) {
      if (!route.isCurrent && route.settings.name == AppRoutes.login) {
        foundLogin = true;
        return true;
      }
      return route.isFirst;
    });
    if (!foundLogin) {
      try {
        navigator.pushReplacementNamed(AppRoutes.login);
      } catch (_) {
        navigator.maybePop();
      }
    }
  }

  Future<void> _handleResetPassword() async {
    if (_isLoading) return;
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isLoading = true;
      });

      var sent = false;
      try {
        await _authRepository.resetPassword(
          email: _emailController.text.trim(),
        );
        if (!mounted) return;
        sent = true;

        SnackbarUtils.showSuccess(
          context,
          'Password reset link sent! Check your email inbox & Spam folder.',
        );
      } catch (e) {
        if (!mounted) return;
        final appException = AppException.fromFirebaseException(e);
        SnackbarUtils.showError(context, appException.message);
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
      // Outside the try: a navigation problem must never be reported as a
      // failed reset (the email has already been sent).
      if (sent) {
        await Future.delayed(const Duration(milliseconds: 1500));
        if (mounted) _navigateToLogin();
      }
    }
  }

  OutlineInputBorder _pillBorder(Color color, {double width = 1.2}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(28.0),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.white,
      body: AuthBackground(
        assetPath: AppAssets.bg6,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12.0, top: 8.0),
                  child: IconButton(
                    onPressed: _navigateToLogin,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      size: 26,
                      color: AppColors.titleNavy,
                    ),
                    tooltip: 'Back to Login',
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28.0,
                      vertical: 12.0,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _EnvelopeLockIllustration(),
                          const SizedBox(height: 18),
                          const Text(
                            'Forgot Password?',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.titleNavy,
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            "Enter your email address and\nwe'll send you a reset link.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.splashTaglineNavy,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 28),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28.0),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.titleNavy
                                      .withValues(alpha: 0.06),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _handleResetPassword(),
                              validator: Validators.validateEmail,
                              style: const TextStyle(
                                color: AppColors.titleNavy,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor:
                                    Colors.white.withValues(alpha: 0.94),
                                hintText: 'Email Address',
                                hintStyle: TextStyle(
                                  color: AppColors.splashTaglineNavy
                                      .withValues(alpha: 0.65),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                                prefixIcon: const Padding(
                                  padding:
                                      EdgeInsets.only(left: 18, right: 10),
                                  child: Icon(
                                    Icons.mark_email_unread_outlined,
                                    color: AppColors.titleNavy,
                                    size: 20,
                                  ),
                                ),
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                border: _pillBorder(AppColors.borderBlue),
                                enabledBorder:
                                    _pillBorder(AppColors.borderBlue),
                                focusedBorder: _pillBorder(
                                  AppColors.splashButtonTop,
                                  width: 1.8,
                                ),
                                errorBorder: _pillBorder(AppColors.error),
                                focusedErrorBorder: _pillBorder(
                                  AppColors.error,
                                  width: 1.8,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          AppButton(
                            text: 'Send Reset Link',
                            onPressed: _handleResetPassword,
                            isLoading: _isLoading,
                            height: 52,
                            borderRadius: 28,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            gradient: const LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Color(0xFF1BBCE3),
                                Color(0xFF0092A8),
                              ],
                            ),
                            borderColor: Colors.white.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 22),
                          GestureDetector(
                            onTap: _navigateToLogin,
                            behavior: HitTestBehavior.opaque,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: 8.0,
                                horizontal: 16.0,
                              ),
                              child: Text(
                                'Back to Login',
                                style: TextStyle(
                                  color: AppColors.titleNavy,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom vector envelope + padlock hero graphic styled for Forgot Password.
class _EnvelopeLockIllustration extends StatelessWidget {
  const _EnvelopeLockIllustration();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 136,
      height: 124,
      child: CustomPaint(
        painter: _EnvelopeLockPainter(),
      ),
    );
  }
}

class _EnvelopeLockPainter extends CustomPainter {
  const _EnvelopeLockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft backdrop foliage/sparkle ovals flanking the envelope
    final accentPaint = Paint()
      ..color = const Color(0xFF4FC3E8).withValues(alpha: 0.25);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.12, h * 0.50),
        width: w * 0.10,
        height: h * 0.16,
      ),
      accentPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.08, h * 0.37),
        width: w * 0.06,
        height: h * 0.09,
      ),
      accentPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.89, h * 0.43),
        width: w * 0.08,
        height: h * 0.13,
      ),
      accentPaint,
    );

    // Subtle ground drop shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.94),
        width: w * 0.62,
        height: h * 0.07,
      ),
      Paint()
        ..color = const Color(0xFF0A3967).withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    final envLeft = w * 0.18;
    final envRight = w * 0.82;
    final envTop = h * 0.41;
    final envBottom = h * 0.91;
    final envCenterX = w * 0.50;

    // 1. Open top flap behind the card
    final topFlap = Path()
      ..moveTo(envLeft, envTop)
      ..quadraticBezierTo(envCenterX, h * 0.05, envCenterX, h * 0.09)
      ..quadraticBezierTo(envCenterX, h * 0.05, envRight, envTop)
      ..close();
    canvas.drawPath(
      topFlap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2CE0EC), Color(0xFF0692C4)],
        ).createShader(Rect.fromLTRB(envLeft, h * 0.08, envRight, envTop)),
    );

    // 2. Dark navy inner envelope lining
    final innerPocket = Path()
      ..moveTo(envLeft, envTop)
      ..lineTo(envRight, envTop)
      ..lineTo(envRight, envBottom - 10)
      ..lineTo(envLeft, envBottom - 10)
      ..close();
    canvas.drawPath(innerPocket, Paint()..color = const Color(0xFF0A3E73));

    // 3. Sliding card rising from inside the envelope
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.27, h * 0.19, w * 0.73, h * 0.76),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      cardRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEAFBFE), Color(0xFFB5ECFB)],
        ).createShader(cardRect.outerRect),
    );
    canvas.drawRRect(
      cardRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.85),
    );

    // 4. Dark-navy padlock centered on the card
    final lockCenter = Offset(envCenterX, h * 0.43);
    final shackleRect = Rect.fromCenter(
      center: Offset(lockCenter.dx, lockCenter.dy - 10),
      width: 17,
      height: 19,
    );
    canvas.drawArc(
      shackleRect,
      3.14159,
      3.14159,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF0B4E91),
    );

    final lockBody = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(lockCenter.dx, lockCenter.dy + 3),
        width: 26,
        height: 21,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      lockBody,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1467B5), Color(0xFF093A6E)],
        ).createShader(lockBody.outerRect),
    );

    // Keyhole on padlock
    final keyholePaint = Paint()..color = const Color(0xFFE7FAFE);
    canvas.drawCircle(
      Offset(lockCenter.dx, lockCenter.dy + 1),
      2.6,
      keyholePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(lockCenter.dx, lockCenter.dy + 5.2),
          width: 2.2,
          height: 5.0,
        ),
        const Radius.circular(1),
      ),
      keyholePaint,
    );

    // 5. Left & right foreground envelope side flaps
    final leftFlap = Path()
      ..moveTo(envLeft, envTop)
      ..lineTo(envCenterX, h * 0.67)
      ..lineTo(envLeft, envBottom - 8)
      ..quadraticBezierTo(envLeft, envBottom, envLeft + 8, envBottom)
      ..lineTo(envLeft, envBottom)
      ..close();
    canvas.drawPath(
      leftFlap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17C7E4), Color(0xFF028FD1)],
        ).createShader(Rect.fromLTRB(envLeft, envTop, envCenterX, envBottom)),
    );

    final rightFlap = Path()
      ..moveTo(envRight, envTop)
      ..lineTo(envCenterX, h * 0.67)
      ..lineTo(envRight, envBottom)
      ..close();
    canvas.drawPath(
      rightFlap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF08B1DC), Color(0xFF047EC2)],
        ).createShader(Rect.fromLTRB(envCenterX, envTop, envRight, envBottom)),
    );

    // 6. Crisp bottom front triangular fold
    final bottomFlap = Path()
      ..moveTo(envLeft + 2, envBottom)
      ..lineTo(envCenterX, h * 0.61)
      ..lineTo(envRight - 2, envBottom)
      ..close();
    canvas.drawPath(
      bottomFlap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF39E2F6), Color(0xFF06A9D6)],
        ).createShader(
          Rect.fromLTRB(envLeft, h * 0.61, envRight, envBottom),
        ),
    );

    // Subtle crisp top highlight along bottom fold
    canvas.drawLine(
      Offset(envLeft + 2, envBottom),
      Offset(envCenterX, h * 0.61),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.1,
    );
    canvas.drawLine(
      Offset(envCenterX, h * 0.61),
      Offset(envRight - 2, envBottom),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _EnvelopeLockPainter oldDelegate) => false;
}
