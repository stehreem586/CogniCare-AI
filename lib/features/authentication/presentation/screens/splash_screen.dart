import 'package:flutter/material.dart';
import '../../../../services/auth_state_service.dart';
import '../../../../app/app_navigator.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_constants.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../widgets/splash_background.dart';
import '../widgets/splash_header_widget.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  bool _isCheckingAuth = true;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _animationController.forward();
    _checkAuthState();
  }

  Future<void> _checkAuthState() async {
    try {
      // No fixed delay: wait only until Firebase has restored the saved
      // sign-in (instant on mobile, a moment on the web), then load the
      // profile. Signed-out users see the welcome screen right away.
      final firebaseUser = await AuthStateService.instance.authStateChanges
          .first
          .timeout(const Duration(seconds: 4), onTimeout: () => null);
      if (!mounted) return;
      final user = firebaseUser == null
          ? null
          : await AuthRepositoryImpl().getCurrentUser().timeout(
              const Duration(seconds: 6),
              onTimeout: () => null,
            );
      if (!mounted) return;

      if (user != null) {
        AppNavigator.signedIn(context, user);
      } else {
        setState(() {
          _isCheckingAuth = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isCheckingAuth = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onGetStartedPressed() {
    AppNavigator.push(context, AppRoutes.signup);
  }

  void _onSignInPressed() {
    AppNavigator.push(context, AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: SplashBackground(
        child: SafeArea(
          child: _isCheckingAuth
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                )
              : FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxHeight < 680;
                        final innerWidth = constraints.maxWidth - 32;
                        return Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            compact ? 16 : 32,
                            16,
                            compact ? 20 : 34,
                          ),
                          child: Column(
                            children: [
                              const Spacer(flex: 2),
                              SplashHeaderWidget(
                                compact: compact,
                                maxWidth: innerWidth,
                                maxHeight: constraints.maxHeight,
                              ),
                              const Spacer(flex: 3),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 290),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: compact ? 48 : 54,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          AppColors.splashButtonTop,
                                          AppColors.splashButtonBottom,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(28),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.65,
                                        ),
                                        width: 1.3,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF04224A)
                                              .withValues(alpha: 0.45),
                                          blurRadius: 16,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: ElevatedButton(
                                      onPressed: _onGetStartedPressed,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        shadowColor: Colors.transparent,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(28),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            AppStrings.getStarted,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                          SizedBox(width: 12),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 20,
                                            color: Colors.white,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              GestureDetector(
                                onTap: _onSignInPressed,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 12,
                                  ),
                                  child: RichText(
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.white.withValues(
                                          alpha: 0.92,
                                        ),
                                      ),
                                      children: const [
                                        TextSpan(
                                          text: AppStrings.alreadyHaveAccount,
                                        ),
                                        TextSpan(
                                          text: AppStrings.signIn,
                                          style: TextStyle(
                                            color: Color(0xFF39E8DF),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
