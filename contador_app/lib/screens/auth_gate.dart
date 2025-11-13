import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_screen.dart';
import 'dashboard_screen.dart';

/// AuthGate - Protege las rutas verificando autenticación
/// Solo permite acceso al Dashboard si el usuario está logueado
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Mientras verifica autenticación
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Si hay un usuario autenticado
        if (snapshot.hasData) {
          return const DashboardScreen();
        }

        // Si no hay usuario, mostrar login
        return const LoginScreen();
      },
    );
  }
}
