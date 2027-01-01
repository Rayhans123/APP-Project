import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_lock.dart';
import '../../core/localization.dart';

/// Covers the app while the PIN has not been entered.
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen> {
  final _controller = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(appLockProvider).biometricEnabled) _tryBiometric();
    });
  }

  Future<void> _tryBiometric() async {
    final lock = ref.read(appLockProvider);
    if (!lock.biometricEnabled) return;
    setState(() => _checking = true);
    final ok = await lock.authenticateBiometric();
    if (!mounted) return;
    setState(() {
      _checking = false;
      if (!ok && _error == null) {
        _error = 'Biometrik dibatalkan. Gunakan PIN.';
      }
    });
    if (ok) ref.read(appLockedProvider.notifier).unlock();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _controller.text.trim();
    if (pin.isEmpty) return;
    setState(() => _checking = true);
    final lock = ref.read(appLockProvider);
    final wait = lock.retryAfter;
    if (wait > Duration.zero) {
      setState(() {
        _checking = false;
        _error = AppLock.tooManyAttemptsMessage(wait);
      });
      return;
    }
    // Give the keyboard a frame to hide before the gate opens.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    final ok = lock.verify(pin);
    if (!mounted) return;
    final after = lock.retryAfter;
    setState(() {
      _checking = false;
      _error = ok
          ? null
          : after > Duration.zero
          ? AppLock.tooManyAttemptsMessage(after)
          : 'PIN salah. Coba lagi.';
      if (ok) _controller.clear();
    });
    if (ok) ref.read(appLockedProvider.notifier).unlock();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    // The gesture detector stops taps from reaching the screen behind the
    // lock, which is only painted, not removed from the tree.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Material(
        color: palette.background,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(
                          AppRadius.iconContainer,
                        ),
                      ),
                      child: Icon(
                        Icons.lock_outline,
                        color: palette.primary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(tr('Finora terkunci'), style: text.headlineLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Masukkan PIN untuk membuka aplikasi.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    TextField(
                      controller: _controller,
                      autofocus: true,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: AppLock.maxLength,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.center,
                      style: text.headlineMedium?.copyWith(letterSpacing: 10),
                      decoration: InputDecoration(
                        counterText: '',
                        errorText: _error,
                        hintText: tr('••••'),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _checking ? null : _submit,
                        child: Text(_checking ? 'Memeriksa…' : 'Buka'),
                      ),
                    ),
                    if (ref.watch(appLockProvider).biometricEnabled) ...[
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _checking ? null : _tryBiometric,
                          icon: const Icon(Icons.fingerprint, size: 20),
                          label: Text(tr('Buka dengan biometrik')),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
