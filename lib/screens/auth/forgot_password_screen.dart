import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tourism_app/providers/app_state_provider.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  static const Color _primaryColor = Color(0xFF1877F2);

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBackButton(context),
              const SizedBox(height: 26),
              Text(
                "Forgot Password",
                style: GoogleFonts.playfairDisplay(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Enter your email and we'll send reset instructions.",
                style: GoogleFonts.poppins(
                  color: colors.onSurface.withValues(alpha: 0.62),
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 34),
              _ResetEmailField(controller: _emailController),
              const SizedBox(height: 34),
              _buildResetButton(context),
              const SizedBox(height: 24),
              _buildSignInRow(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () => Navigator.maybePop(context),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 18,
          color: colors.onSurface,
        ),
      ),
    );
  }

  Widget _buildResetButton(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: ForgotPasswordScreen._primaryColor.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : () => _sendResetLink(context),
        style: ElevatedButton.styleFrom(
          backgroundColor: ForgotPasswordScreen._primaryColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(
                "Send Reset Link",
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  Widget _buildSignInRow(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            "Remember your password? ",
            style: GoogleFonts.poppins(
              color: colors.onSurface.withValues(alpha: 0.62),
              fontSize: 15,
            ),
          ),
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                "Sign in",
                style: GoogleFonts.poppins(
                  color: ForgotPasswordScreen._primaryColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendResetLink(BuildContext context) async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showMessage('Please enter your email');
      return;
    }

    setState(() => _isLoading = true);

    try {
      await context.read<AppStateProvider>().sendPasswordResetEmail(email);
      if (!context.mounted) return;
      _showMessage('Password reset link sent. Please check your email.');
    } on AuthException catch (error) {
      if (!context.mounted) return;
      _showMessage(_friendlyAuthError(error.message));
    } catch (_) {
      if (!context.mounted) return;
      _showMessage('Could not send reset link. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: GoogleFonts.poppins())),
    );
  }

  String _friendlyAuthError(String message) {
    final normalized = message.toLowerCase();
    if (normalized.contains('rate limit') ||
        normalized.contains('email rate limit')) {
      return 'Supabase email limit reached. Wait about 1 hour, or disable email confirmation / add custom SMTP in Supabase.';
    }
    return message;
  }
}

class _ResetEmailField extends StatelessWidget {
  const _ResetEmailField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Email",
          style: GoogleFonts.poppins(
            color: colors.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 9),
        TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          style: GoogleFonts.poppins(color: colors.onSurface),
          decoration: _inputDecoration(
            context,
            hint: "enter your email",
            icon: Icons.email_outlined,
          ),
        ),
      ],
    );
  }
}

InputDecoration _inputDecoration(
  BuildContext context, {
  required String hint,
  required IconData icon,
}) {
  final colors = Theme.of(context).colorScheme;

  return InputDecoration(
    hintText: hint,
    hintStyle: GoogleFonts.poppins(
      color: const Color(0xFF9CA3AF),
      fontSize: 14,
      fontWeight: FontWeight.w500,
    ),
    prefixIcon: Icon(icon, color: ForgotPasswordScreen._primaryColor, size: 22),
    filled: true,
    fillColor: colors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: colors.outline.withValues(alpha: 0.16)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(
        color: ForgotPasswordScreen._primaryColor,
        width: 1.4,
      ),
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide.none,
    ),
  );
}
