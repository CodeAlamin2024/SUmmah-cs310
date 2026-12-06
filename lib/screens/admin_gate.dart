import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'admin_sign_in_screen.dart';

/// Protects the admin screens (S7, S8, S9).
///
/// Shows [child] only while an admin is signed in. Otherwise, for example
/// after signing out, it shows the sign-in screen (S5) instead, so a
/// signed-out user can never reach a protected screen, even with the back
/// button.
class AdminGate extends StatelessWidget {
  const AdminGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.isCheckingSession) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isSignedIn) return const AdminSignInScreen();
    return child;
  }
}
