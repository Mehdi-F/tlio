import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../l10n/localization_context.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;

  Future<void> _signIn() async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('login.failed');
    setState(() => _busy = true);
    try {
      await context.read<AuthProvider>().signInWithGoogle();
    } catch (e) {
      debugPrint('Sign-in failed: $e');
      // Closing the window is a choice, not a failure.
      if (!'$e'.contains('popup-closed') && !'$e'.contains('cancel')) {
        messenger.showSnackBar(SnackBar(content: Text(failed)));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.3),
            radius: 1.1,
            colors: [context.colorSurface, context.colorBackground],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/icon/icon_foreground.png', width: 96, height: 96),
              const SizedBox(height: 20),
              const Text(
                'The Library Is Open',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.accent, letterSpacing: 0.3),
              ),
              const SizedBox(height: 8),
              Text(context.tr('login.tagline'), style: TextStyle(color: context.colorTextSecondary, fontSize: 14)),
              const SizedBox(height: 40),
              FilledButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: const Icon(Icons.login),
                label: Text(context.tr('login.signInWithGoogle')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
