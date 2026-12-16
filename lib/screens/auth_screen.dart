import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';

class AuthScreen extends StatefulWidget {
  final AuthService authService;
  final VoidCallback onAuthenticated;

  const AuthScreen({
    super.key,
    required this.authService,
    required this.onAuthenticated,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLoading = true;
  bool _isSetupMode = false;
  bool _biometricsAvailable = false;

  String _enteredPin = '';
  String? _firstPinDraft;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initAuth();
  }

  Future<void> _initAuth() async {
    final hasPin = await widget.authService.hasPinSetup();
    final canBio = await widget.authService.canUseBiometrics();
    final bioEnabled = await widget.authService.isBiometricsEnabled();

    if (!mounted) return;
    setState(() {
      _isSetupMode = !hasPin;
      _biometricsAvailable = canBio && bioEnabled;
      _isLoading = false;
    });

    if (!_isSetupMode && _biometricsAvailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerBiometrics();
      });
    }
  }

  Future<void> _triggerBiometrics() async {
    if (!mounted || _isSetupMode) return;
    final success = await widget.authService.authenticateWithBiometrics();
    if (!mounted) return;
    if (success) {
      widget.onAuthenticated();
    }
  }

  void _onDigitPressed(String digit) {
    if (_enteredPin.length >= 4) return;
    HapticFeedback.lightImpact();

    setState(() {
      _errorMessage = null;
      _enteredPin += digit;
    });

    if (_enteredPin.length == 4) {
      _handleCompletePin();
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _errorMessage = null;
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  Future<void> _handleCompletePin() async {
    final pin = _enteredPin;

    if (_isSetupMode) {
      if (_firstPinDraft == null) {
        setState(() {
          _firstPinDraft = pin;
          _enteredPin = '';
        });
        return;
      }

      if (pin == _firstPinDraft) {
        await widget.authService.setPin(pin);
        if (!mounted) return;
        widget.onAuthenticated();
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _firstPinDraft = null;
          _enteredPin = '';
          _errorMessage = 'PINs did not match. Please try again.';
        });
      }
      return;
    }

    final valid = await widget.authService.verifyPin(pin);
    if (!mounted) return;
    if (valid) {
      widget.onAuthenticated();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _enteredPin = '';
        _errorMessage = 'Incorrect PIN. Please try again.';
      });
    }
  }

  String get _title {
    if (_isSetupMode) {
      return _firstPinDraft == null ? 'Create 4-Digit PIN' : 'Confirm Your PIN';
    }
    return 'Unlock PrivateVault';
  }

  String get _subtitle {
    if (_isSetupMode) {
      return _firstPinDraft == null
          ? 'Set a 4-digit PIN to protect your hidden photos and videos.'
          : 'Re-enter your 4-digit PIN to confirm.';
    }
    return _biometricsAvailable
        ? 'Use fingerprint/face unlock or enter your 4-digit PIN.'
        : 'Enter your 4-digit PIN to continue.';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 36,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final filled = index < _enteredPin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      border: Border.all(
                        color: filled
                            ? theme.colorScheme.primary
                            : Colors.white38,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 22,
                child: _errorMessage != null
                    ? Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    : null,
              ),
              const Spacer(),
              _buildKeypad(theme),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad(ThemeData theme) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row
                  .map((digit) => _KeypadButton(
                        label: digit,
                        onTap: () => _onDigitPressed(digit),
                      ))
                  .toList(),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (!_isSetupMode && _biometricsAvailable)
              _KeypadIconButton(
                icon: Icons.fingerprint_rounded,
                tooltip: 'Biometric Unlock',
                onTap: _triggerBiometrics,
              )
            else
              const SizedBox(width: 76, height: 76),
            _KeypadButton(
              label: '0',
              onTap: () => _onDigitPressed('0'),
            ),
            _KeypadIconButton(
              icon: Icons.backspace_outlined,
              tooltip: 'Backspace',
              onTap: _onBackspace,
            ),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeypadButton({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Material(
        color: const Color(0xFF1E2333),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeypadIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _KeypadIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 76,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, size: 28, color: Colors.white70),
      ),
    );
  }
}
