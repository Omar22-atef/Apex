import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/validators.dart';
import '../services/auth_controller.dart';
import '../widgets/auth_scaffold.dart';

enum _ResetStage { email, code, done }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _auth = AuthController.instance;

  _ResetStage _stage = _ResetStage.email;
  bool _isSubmitting = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Stage 1 (and "Resend code"): email the code
  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    if (_stage == _ResetStage.email &&
        !_emailFormKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSubmitting = true);
    final error =
    await _auth.requestPasswordReset(_emailController.text.trim());
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (error != null) {
      _showMessage(error);
      return;
    }

    _showMessage('If an account exists with this email, you will receive a password reset code.',);
    setState(() => _stage = _ResetStage.code);
  }

  // Stage 2: verify the code + save the new password
  Future<void> _resetPassword() async {
    FocusScope.of(context).unfocus();
    if (!_resetFormKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final error = await _auth.resetPasswordWithCode(
      email: _emailController.text,
      code: _codeController.text,
      newPassword: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (error != null) {
      _showMessage(error);
      return;
    }
    setState(() => _stage = _ResetStage.done);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Forgot password?',
      subtitle: switch (_stage) {
        _ResetStage.email => "No worries — we'll email you a reset code.",
        _ResetStage.code => 'Enter the code from your email.',
        _ResetStage.done => 'All set!',
      },
      showBackButton: true,
      child: switch (_stage) {
        _ResetStage.email => _buildEmailForm(),
        _ResetStage.code => _buildResetForm(),
        _ResetStage.done => _buildDone(),
      },
    );
  }

  Widget _buildEmailForm() {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.spaceSm),
          Text('Reset Password', style: AppTextStyles.headlineMedium),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            'Enter the email linked to your membership account.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceLg),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            validator: Validators.email,
            onFieldSubmitted: (_) => _sendCode(),
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'you@example.com',
              prefixIcon: Icon(Icons.mail_outline),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceLg),
          _SubmitButton(
            label: 'Send Code',
            isLoading: _isSubmitting,
            onPressed: _sendCode,
          ),
        ],
      ),
    );
  }

  Widget _buildResetForm() {
    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.spaceSm),
          Text('Enter Code', style: AppTextStyles.headlineMedium),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            'If an account exists with this email, you will receive a password reset code.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceLg),

          // Code
          TextFormField(
            controller: _codeController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 8,
            style: AppTextStyles.headlineSmall.copyWith(letterSpacing: 6),
            validator: (value) {
              if (!RegExp(r'^\d{6,8}$').hasMatch((value ?? '').trim())) {
                return 'Enter the code from the email';
              }
              return null;
            },
            decoration: const InputDecoration(
              labelText: 'Reset code',
              counterText: '',
              prefixIcon: Icon(Icons.pin_outlined),
            ),
          ),
          const SizedBox(height: AppSpacing.itemSpacing),

          // New password
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            validator: Validators.password,
            decoration: InputDecoration(
              labelText: 'New password',
              helperText: 'At least 8 characters, with letters and numbers',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.itemSpacing),

          // Confirm
          TextFormField(
            controller: _confirmController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            validator: (value) =>
                Validators.confirmPassword(value, _passwordController.text),
            onFieldSubmitted: (_) => _resetPassword(),
            decoration: const InputDecoration(
              labelText: 'Confirm new password',
              prefixIcon: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceLg),

          _SubmitButton(
            label: 'Reset Password',
            isLoading: _isSubmitting,
            onPressed: _resetPassword,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: _isSubmitting ? null : _sendCode,
                child: const Text('Resend code'),
              ),
              TextButton(
                onPressed: _isSubmitting
                    ? null
                    : () => setState(() => _stage = _ResetStage.email),
                child: const Text('Change email'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDone() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.spaceLg),
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.limeNeon,
              shape: BoxShape.circle,
              boxShadow: AppEffects.limeActiveGlow,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 42,
              color: AppColors.midnightBlack,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Text(
          'Password updated',
          textAlign: TextAlign.center,
          style: AppTextStyles.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          'You can now log in with your new password.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.spaceXl),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Back to Log In'),
        ),
      ],
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: AppColors.midnightBlack,
        ),
      )
          : Text(label),
    );
  }
}