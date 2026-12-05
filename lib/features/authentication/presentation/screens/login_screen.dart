import 'package:flutter/material.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../services/auth_state_service.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../widgets/auth_background.dart';
import '../widgets/password_field.dart';

class LoginScreen extends StatefulWidget {
  final AuthRepository? authRepository;

  const LoginScreen({super.key, this.authRepository});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final AuthRepository _authRepository;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    _authRepository = widget.authRepository ?? AuthRepositoryImpl();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return; // ignore repeated Enter / taps while signing in
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isLoading = true;
      });

      try {
        final user = await _authRepository.signInWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

        if (!mounted) return;
        setState(() {
          _isLoading = false;
        });

        if (user != null) {
          AuthStateService.instance.setCurrentUser(user);
          SnackbarUtils.showSuccess(context, 'Logged in successfully!');

          if (user.role == 'caregiver') {
            Navigator.of(context).pushNamedAndRemoveUntil(
              AppRoutes.caregiverDashboard,
              (route) => false,
            );
          } else {
            Navigator.of(context).pushNamedAndRemoveUntil(
              AppRoutes.adaptiveTherapy,
              (route) => false,
            );
          }
        }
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
    }
  }

  void _navigateToForgotPassword() {
    Navigator.of(context).pushNamed(AppRoutes.forgotPassword);
  }

  void _navigateToSignUp() {
    Navigator.of(context).pushNamed(AppRoutes.signup);
  }

  @override
  Widget build(BuildContext context) {
    // Render only the glowing brain + orbit ring slice from CogniCare AI Logo.png (Y=232..938)
    // above crisp selectable title & tagline text matching the splash screen palette.
    const double brainIconWidth = 128.0;
    const double rawLogoHeight = brainIconWidth * 1.5;
    const double brainTopFrac = 232 / 1536;
    const double brainBottomFrac = 938 / 1536;

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.white,
      body: AuthBackground(
        assetPath: AppAssets.bg1,
        child: SafeArea(
          child: Column(
            children: [
              const AuthBackButton(),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24.0,
                      vertical: 8.0,
                    ),
                    child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: brainIconWidth,
                            height: (brainBottomFrac - brainTopFrac) * rawLogoHeight,
                            child: ClipRect(
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned(
                                    top: -brainTopFrac * rawLogoHeight,
                                    left: 0,
                                    right: 0,
                                    height: rawLogoHeight,
                                    child: Image.asset(
                                      AppAssets.logo,
                                      width: brainIconWidth,
                                      height: rawLogoHeight,
                                      fit: BoxFit.contain,
                                      errorBuilder: (context, error, stackTrace) {
                                        return const Icon(
                                          Icons.psychology,
                                          size: 80,
                                          color: AppColors.splashButtonTop,
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          RichText(
                            textAlign: TextAlign.center,
                            text: const TextSpan(
                              children: [
                                TextSpan(
                                  text: AppStrings.appTitlePrefix,
                                  style: TextStyle(
                                    color: AppColors.titleNavy,
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                TextSpan(
                                  text: AppStrings.appTitleSuffix,
                                  style: TextStyle(
                                    color: AppColors.splashTeal,
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            AppStrings.tagline,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.splashTaglineNavy,
                              fontSize: 15,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Login',
                      style: TextStyle(
                        color: AppColors.titleNavy,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Email Address',
                      hintText: 'ahmed@example.com',
                      icon: Icons.mail_outline_rounded,
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: Validators.validateEmail,
                    ),
                    PasswordField(
                      labelText: 'Password',
                      hintText: '•••••••••',
                      controller: _passwordController,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _handleLogin(),
                      validator: Validators.validateLoginPassword,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        GestureDetector(
                          onTap: _navigateToForgotPassword,
                          behavior: HitTestBehavior.opaque,
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(
                              color: AppColors.splashButtonBottom,
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      text: 'Login',
                      onPressed: _handleLogin,
                      isLoading: _isLoading,
                      height: 52,
                      borderRadius: 26,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      gradient: AppColors.splashButtonGradient,
                      borderColor: Colors.white.withValues(alpha: 0.65),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: GestureDetector(
                        onTap: _navigateToSignUp,
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6.0,
                            horizontal: 12.0,
                          ),
                          child: RichText(
                            textAlign: TextAlign.center,
                            text: const TextSpan(
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.splashTaglineNavy,
                              ),
                              children: [
                                TextSpan(
                                  text: "Don't have an account? ",
                                ),
                                TextSpan(
                                  text: 'Sign Up',
                                  style: TextStyle(
                                    color: AppColors.splashButtonBottom,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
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
