// ignore_for_file: use_build_context_synchronously

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:animate_do/animate_do.dart';
import 'package:flutter_ui_toolbox/flutter_ui_toolbox.dart' hide AppTextField;
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/theme/app_theme.dart';
import 'package:shree_krishna_emb/routes/app_routes.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';
import 'package:shree_krishna_emb/core/di/service_locator.dart';
import 'package:shree_krishna_emb/core/utils/validators.dart';
import 'package:shree_krishna_emb/data/services/remembered_login_store.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_bloc.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_event.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_state.dart';
import 'package:shree_krishna_emb/screens/auth/complete_profile_screen.dart';
import 'package:shree_krishna_emb/widgets/legal_consent_text.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late TextEditingController _emailController;
  late TextEditingController _passwordController;

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _passwordPrefilled = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController()
      ..addListener(_onPasswordChanged);

    _loadRememberedCredentials();
  }

  Future<void> _loadRememberedCredentials() async {
    final login = await getIt<RememberedLoginStore>().read();
    if (login == null || !mounted) return;
    setState(() {
      _rememberMe = true;
      _emailController.text = login.email;
      _passwordController.text = login.password;
      _passwordPrefilled = login.password.isNotEmpty;
    });
  }

  /// A remembered password can be used but never shown: revealing it clears the
  /// field, so whoever holds the phone can't read the owner's password.
  void _togglePasswordVisibility() {
    setState(() {
      if (_passwordPrefilled) _passwordController.clear();
      _obscurePassword = !_obscurePassword;
    });
  }

  void _onPasswordChanged() {
    if (_passwordController.text.isEmpty) _passwordPrefilled = false;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: BlocListener<AuthBloc, AuthState>(
        // AuthBloc is shared, so screens lower in the stack hear every state
        // too. Only the visible one may navigate or show messages.
        listenWhen: (_, _) => ModalRoute.of(context)?.isCurrent ?? true,
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            AppSnackbar.showSuccess('Signed in successfully!');
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                AppRoutes.navigateToHome(context);
              }
            });
          } else if (state is AuthNewGoogleUser) {
            AppRoutes.navigateToCompleteProfile(
              context,
              CompleteProfileArgs(type: 'google', user: state.user),
            );
          } else if (state is AuthNewPhoneUser) {
            // Number verified instantly, without the OTP screen.
            AppRoutes.navigateToCompleteProfile(
              context,
              CompleteProfileArgs(
                type: 'phone',
                user: state.user,
                phoneNumber: state.phoneNumber,
              ),
            );
          } else if (state is AuthPhoneOtpSent) {
            AppRoutes.push(
              context,
              AppRoutes.otpVerification,
              arguments: {
                'verificationId': state.verificationId,
                'phoneNumber': state.phoneNumber,
              },
            );
          } else if (state is AuthSuspended) {
            AppSnackbar.showError(
              AppLocalization.strings.accountSuspendedMessage,
            );
          } else if (state is AuthError) {
            AppSnackbar.showError(state.message);
          }
        },
        child: Stack(
          children: [
            _buildBackgroundDecoration(),
            SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 48),
                    _buildHeader(context, strings),
                    const SizedBox(height: 40),
                    _buildLoginCard(context, strings),
                    const SizedBox(height: 24),
                    _buildSocialLogin(context, strings),
                    const SizedBox(height: 24),
                    const LegalConsentText(),
                    const SizedBox(height: 24),
                    _buildSignUpLink(context, strings),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackgroundDecoration() {
    return Stack(
      children: [
        Positioned(
          right: -100,
          bottom: -100,
          child: FadeInDown(
            duration: const Duration(milliseconds: 800),
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primaryLight.withValues(alpha: 0.1),
              ),
            ),
          ),
        ),
        Positioned(
          left: -50,
          top: 100,
          child: FadeInUp(
            duration: const Duration(milliseconds: 800),
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF8FA7FE).withValues(alpha: 0.08),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, dynamic strings) {
    return FadeInDown(
      duration: const Duration(milliseconds: 600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.primaryLight.withValues(alpha: 0.15),
            ),
            child: Icon(Icons.spa, size: 34, color: AppTheme.primaryDark),
          ).centered,
          const SizedBox(height: 16),
          Text(
            'Welcome Back',
            style: AppTextStyles.headlineLarge(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Sign in to your ${AppLocalization.strings.appName} account',
            style: AppTextStyles.bodyLarge(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard(BuildContext context, dynamic strings) {
    return FadeInUp(
      duration: const Duration(milliseconds: 700),
      delay: const Duration(milliseconds: 200),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildEmailField(context),
            const SizedBox(height: 20),
            _buildPasswordField(context),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildRememberMeRow(context).expanded(),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      AppRoutes.push(context, AppRoutes.forgotPassword);
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 24),
                    ),
                    child: Text(
                      'Forgot Password?',
                      style: AppTextStyles.labelMedium(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildLoginButton(context, strings),
          ],
        ),
      ),
    );
  }

  Widget _buildEmailField(BuildContext context) {
    return AppTextField(
      label: 'Email Address',
      hint: 'you@example.com',
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: .next,
      prefixIcon: Icon(
        Icons.mail_outline,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        size: 20,
      ),
    );
  }

  Widget _buildPasswordField(BuildContext context) {
    return AppTextField(
      label: 'Password',
      hint: 'Enter your password',
      controller: _passwordController,
      obscureText: _obscurePassword,
      prefixIcon: Icon(
        Icons.lock_outline,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        size: 20,
      ),
      textInputAction: .done,
      suffixIcon: GestureDetector(
        onTap: _togglePasswordVisibility,
        child: Icon(
          _obscurePassword ? Icons.visibility_off : Icons.visibility,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          size: 20,
        ),
      ),
    );
  }

  Widget _buildRememberMeRow(BuildContext context) {
    return Row(
      children: [
        Checkbox(
          value: _rememberMe,
          onChanged: (val) => setState(() => _rememberMe = val ?? false),
          activeColor: Theme.of(context).colorScheme.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
        GestureDetector(
          onTap: () => setState(() => _rememberMe = !_rememberMe),
          child: Text(
            AppLocalization.strings.rememberMe,
            style: AppTextStyles.bodySmall(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginButton(BuildContext context, dynamic strings) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final isLoading = state is AuthLoading;

        return SizedBox(
          width: double.infinity,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.primaryDark, const Color(0xFFFF9933)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ElevatedButton(
              onPressed: isLoading ? null : () => _handleEmailSignIn(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: isLoading
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: AppLoader(size: 20, color: AppTheme.surfaceLight),
                    )
                  : Text('Sign In', style: AppTextStyles.button()),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSocialLogin(BuildContext context, dynamic strings) {
    return FadeInUp(
      duration: const Duration(milliseconds: 700),
      delay: const Duration(milliseconds: 400),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  thickness: 1,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Or continue with',
                  style: AppTextStyles.bodySmall(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  thickness: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildSocialButton(
                  context: context,
                  icon: Icons.email_outlined,
                  label: 'Google',
                  onTap: () => _handleGoogleSignIn(context),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSocialButton(
                  context: context,
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  onTap: () => _showPhoneInputDialog(context),
                ),
              ),
            ],
          ),
          // App Store guideline 4.8: Sign in with Apple must be offered
          // wherever Google login is — iOS only by product decision.
          if (!kIsWeb && Platform.isIOS) ...[
            const SizedBox(height: 16),
            _buildSocialButton(
              context: context,
              icon: Icons.apple,
              label: 'Apple',
              onTap: () => _handleAppleSignIn(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSocialButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: colorScheme.outlineVariant, width: 1.5),
          borderRadius: BorderRadius.circular(14),
          color: colorScheme.surfaceContainerLowest,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTextStyles.labelMedium(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignUpLink(BuildContext context, dynamic strings) {
    return FadeInUp(
      duration: const Duration(milliseconds: 700),
      delay: const Duration(milliseconds: 600),
      child: Center(
        child: RichText(
          text: TextSpan(
            text: "Don't have an account? ",
            style: AppTextStyles.bodyMedium(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            children: [
              TextSpan(
                text: 'Sign Up',
                style: AppTextStyles.bodyMedium(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
                recognizer: TapGestureRecognizer()
                  ..onTap = () {
                    AppRoutes.push(context, AppRoutes.signup);
                  },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleEmailSignIn(BuildContext context) async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final emailError = Validators.validateEmail(email);
    if (emailError != null) {
      AppSnackbar.showError(emailError);
      return;
    }

    if (password.isEmpty) {
      AppSnackbar.showError('Password is required');
      return;
    }

    final authBloc = context.read<AuthBloc>();
    final rememberedLogin = getIt<RememberedLoginStore>();
    if (_rememberMe) {
      await rememberedLogin.save(email: email, password: password);
    } else {
      await rememberedLogin.clear();
    }

    if (!mounted) return;

    authBloc.add(SignInEvent(email: email, password: password));
  }

  void _handleGoogleSignIn(BuildContext context) {
    context.read<AuthBloc>().add(const SignInWithGoogleEvent());
  }

  void _handleAppleSignIn(BuildContext context) {
    context.read<AuthBloc>().add(const SignInWithAppleEvent());
  }

  void _showPhoneInputDialog(BuildContext context) {
    final phoneController = TextEditingController();
    final authBloc = context.read<AuthBloc>();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Enter Phone Number'),
        content: TextField(
          controller: phoneController,
          keyboardType: TextInputType.number,
          maxLength: 10,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Phone Number',
            hintText: '98765 43210',
            prefix: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text('+91'),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final phone = phoneController.text.trim();
              final phoneError = Validators.validatePhone(phone);
              if (phoneError != null) {
                AppSnackbar.showError(phoneError);
                return;
              }
              final fullPhoneNumber = '+91$phone';
              log('🔵 [LoginScreen] Phone Dialog - User entered: $phone');
              log(
                '🔵 [LoginScreen] Phone Dialog - Sending to Firebase: $fullPhoneNumber',
              );
              Navigator.pop(dialogContext);
              authBloc.add(SendPhoneOtpEvent(phoneNumber: fullPhoneNumber));
              log(
                '🔵 [LoginScreen] Phone Dialog - SendPhoneOtpEvent dispatched',
              );
            },
            child: const Text('Send OTP'),
          ),
        ],
      ),
    );
  }
}
