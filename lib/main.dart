import 'package:flutter/material.dart';

import 'screens/auth_screen.dart';
import 'screens/vault_home_screen.dart';
import 'services/auth_service.dart';
import 'services/vault_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PrivateVaultApp());
}

class PrivateVaultApp extends StatefulWidget {
  const PrivateVaultApp({super.key});

  @override
  State<PrivateVaultApp> createState() => _PrivateVaultAppState();
}

class _PrivateVaultAppState extends State<PrivateVaultApp>
    with WidgetsBindingObserver {
  final AuthService _authService = AuthService();
  final VaultService _vaultService = VaultService();

  bool _isUnlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-lock the vault when the app goes to background.
    if (state == AppLifecycleState.paused && _isUnlocked) {
      setState(() => _isUnlocked = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF6366F1);
    const backgroundColor = Color(0xFF0D101B);
    const surfaceColor = Color(0xFF151929);

    return MaterialApp(
      title: 'PrivateVault',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          brightness: Brightness.dark,
          primary: primaryColor,
          surface: surfaceColor,
        ),
        scaffoldBackgroundColor: backgroundColor,
        appBarTheme: const AppBarTheme(
          backgroundColor: backgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ),
      home: _isUnlocked
          ? VaultHomeScreen(
              vaultService: _vaultService,
              onLockRequested: () => setState(() => _isUnlocked = false),
            )
          : AuthScreen(
              authService: _authService,
              onAuthenticated: () => setState(() => _isUnlocked = true),
            ),
    );
  }
}
