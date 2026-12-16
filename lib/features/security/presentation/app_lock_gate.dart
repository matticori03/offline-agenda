import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../planner/state/planner_providers.dart';
import '../../widgets_config/services/home_widget_sync_service.dart';
import '../services/biometric_auth_service.dart';

/// Guards [child] behind device biometrics / PIN whenever `biometricLockEnabled` is active.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _locked = false;
  bool _isAuthenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(homeWidgetSyncServiceProvider).syncNow();
    });
    final lockEnabled = ref.read(settingsProvider).biometricLockEnabled;
    if (lockEnabled) {
      _locked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _attemptUnlock());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      ref.read(homeWidgetSyncServiceProvider).syncNow();
    }
    final lockEnabled = ref.read(settingsProvider).biometricLockEnabled;
    if (!lockEnabled) return;

    if (state == AppLifecycleState.paused && !_isAuthenticating) {
      if (!_locked && mounted) {
        setState(() => _locked = true);
      }
    } else if (state == AppLifecycleState.resumed &&
        _locked &&
        !_isAuthenticating) {
      _attemptUnlock();
    }
  }

  Future<void> _attemptUnlock() async {
    if (_isAuthenticating) return;
    _isAuthenticating = true;
    try {
      final ok = await ref.read(biometricAuthServiceProvider).authenticate(
            localizedReason: 'Sblocca Planner Settimanale',
          );
      if (ok && mounted) {
        setState(() => _locked = false);
      }
    } finally {
      _isAuthenticating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockEnabled = ref.watch(
      settingsProvider.select((s) => s.biometricLockEnabled),
    );
    if (!lockEnabled || !_locked) {
      return widget.child;
    }

    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 64,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Planner Settimanale protetto',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Autenticati con impronta digitale, volto o PIN di sistema per continuare.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _attemptUnlock,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Sblocca con impronta o PIN'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
