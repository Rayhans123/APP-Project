import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/auth.dart';
import '../../core/localization.dart';

/// Full-screen login page shown when login is active and the user is not
/// signed in yet.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _obscure = true;
  bool _busy = false;
  bool _success = false;
  bool _register = false;
  String? _error;
  String? _notice;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  void _clearMessages() {
    if (_error == null &&
        _notice == null &&
        _emailError == null &&
        _passwordError == null) {
      return;
    }
    setState(() {
      _error = null;
      _notice = null;
      _emailError = null;
      _passwordError = null;
    });
  }

  Future<void> _submit() async {
    if (_busy || _success) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    String? emailError;
    String? passwordError;
    if (email.isEmpty) {
      emailError = 'Email wajib diisi.';
    } else if (!AuthService.isValidEmail(email)) {
      emailError = 'Masukkan alamat email yang valid.';
    }
    if (password.isEmpty) {
      passwordError = 'Kata sandi wajib diisi.';
    } else if (_register && password.length < AuthService.minPasswordLength) {
      passwordError =
          'Kata sandi minimal ${AuthService.minPasswordLength} karakter.';
    }
    if (emailError != null || passwordError != null) {
      setState(() {
        _emailError = emailError;
        _passwordError = passwordError;
        _error = null;
        _notice = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
      _emailError = null;
      _passwordError = null;
    });

    final auth = ref.read(authServiceProvider);
    final result = _register
        ? await auth.signUp(email: email, password: password)
        : await auth.signIn(email: email, password: password);
    if (!mounted) return;

    if (!result.ok) {
      setState(() {
        _busy = false;
        _error = result.message ?? 'Login gagal. Coba lagi.';
      });
      return;
    }

    if (result.message != null) {
      setState(() {
        _busy = false;
        _register = false;
        _notice = result.message;
        _passwordController.clear();
      });
      return;
    }

    setState(() {
      _busy = false;
      _success = true;
    });
    if (!_reduced) {
      await Future<void>.delayed(const Duration(milliseconds: 420));
    }
    if (!mounted) return;
    await ref.read(loggedInProvider.notifier).login();
  }

  Future<void> _showForgotPassword(bool usesSupabase) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.help_outline),
        title: Text(tr('Lupa kata sandi?')),
        content: Text(
          usesSupabase
              ? 'Akun ini memakai login Supabase. Minta pengelola akun '
                    'mengirim tautan reset kata sandi ke email terdaftar, lalu '
                    'masuk dengan kata sandi baru.'
              : 'Login lokal menyimpan kata sandi di perangkat ini dan tidak '
                    'bisa dikirim lewat email. Minta pemilik perangkat '
                    'mematikan login sementara di Pengaturan, lalu buat akun '
                    'baru.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(tr('Mengerti')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final usesSupabase = ref.watch(authServiceProvider).usesSupabase;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            if (!wide) {
              return Stack(
                children: [
                  Positioned.fill(child: _Backdrop(palette: palette)),
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xxl,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _CompactBrand(palette: palette),
                            const SizedBox(height: AppSpacing.xl),
                            _buildFormCard(
                              context,
                              palette: palette,
                              usesSupabase: usesSupabase,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            return Stack(
              children: [
                Positioned.fill(child: _Backdrop(palette: palette)),
                Row(
                  children: [
                    Expanded(
                      flex: 11,
                      child: _BrandPanel(palette: palette),
                    ),
                    Expanded(
                      flex: 9,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppSpacing.xxxl),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 430),
                            child: _buildFormCard(
                              context,
                              palette: palette,
                              usesSupabase: usesSupabase,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFormCard(
    BuildContext context, {
    required AppPalette palette,
    required bool usesSupabase,
  }) {
    final text = Theme.of(context).textTheme;
    final title = _success
        ? 'Berhasil!'
        : _register
        ? 'Buat Akun'
        : 'Masuk ke Finora';
    final subtitle = _success
        ? 'Membuka data keuanganmu…'
        : _register
        ? 'Daftar dengan email dan kata sandi untuk membuat akun.'
        : usesSupabase
        ? 'Masuk dengan email yang terdaftar di Supabase.'
        : 'Masukkan email dan kata sandi untuk melanjutkan.';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.largeCard),
        border: Border.all(color: palette.border),
        boxShadow: palette.brightness == Brightness.light
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: AnimatedContainer(
              duration: _reduced ? Duration.zero : const Duration(milliseconds: 260),
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: (_success ? palette.income : palette.primary).withValues(
                  alpha: 0.14,
                ),
                borderRadius: BorderRadius.circular(
                  _success ? 32 : AppRadius.iconContainer,
                ),
              ),
              child: Icon(
                _success ? Icons.check_rounded : Icons.lock_outline,
                color: _success ? palette.income : palette.primary,
                size: 30,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(title, textAlign: TextAlign.center, style: text.headlineLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle, textAlign: TextAlign.center, style: text.bodyMedium),
          const SizedBox(height: AppSpacing.xl),
          AnimatedSize(
            duration: _reduced ? Duration.zero : const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: _error == null && _notice == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: (_error != null ? palette.expense : palette.primary)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        border: Border.all(
                          color: (_error != null ? palette.expense : palette.primary)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _error != null
                                ? Icons.error_outline
                                : Icons.info_outline,
                            size: 18,
                            color: _error != null
                                ? palette.expense
                                : palette.primary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              _error ?? _notice!,
                              style: text.bodySmall?.copyWith(
                                color: _error != null
                                    ? palette.expense
                                    : palette.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          TextField(
            controller: _emailController,
            autofocus: !_reduced && !_success,
            enabled: !_success && !_busy,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(
              labelText: tr('Email'),
              hintText: tr('nama@email.com'),
              prefixIcon: const Icon(Icons.mail_outline),
              errorText: _emailError,
            ),
            onChanged: (_) => _clearMessages(),
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _passwordController,
            focusNode: _passwordFocus,
            enabled: !_success && !_busy,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: tr('Kata sandi'),
              prefixIcon: const Icon(Icons.key_outlined),
              errorText: _passwordError,
              helperText: _register
                  ? 'Minimal ${AuthService.minPasswordLength} karakter'
                  : null,
              suffixIcon: IconButton(
                tooltip: _obscure
                    ? 'Tampilkan kata sandi'
                    : 'Sembunyikan kata sandi',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            onChanged: (_) => _clearMessages(),
            onSubmitted: (_) => _submit(),
          ),
          if (!_register && !_success)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () => _showForgotPassword(usesSupabase),
                child: Text(tr('Lupa kata sandi?')),
              ),
            )
          else
            const SizedBox(height: AppSpacing.sm),
          const SizedBox(height: AppSpacing.sm),
          FilledButton(
            onPressed: _busy || _success ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _success
                        ? 'Berhasil'
                        : _register
                        ? 'Daftar'
                        : 'Masuk',
                  ),
          ),
          if (usesSupabase && !_success) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _register = !_register;
                      _emailError = null;
                      _passwordError = null;
                      _error = null;
                      _notice = null;
                    }),
              child: Text(
                _register
                    ? 'Sudah punya akun? Masuk'
                    : 'Belum punya akun? Daftar',
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                usesSupabase ? Icons.cloud_done_outlined : Icons.phone_android,
                size: 14,
                color: palette.textDisabled,
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  usesSupabase
                      ? 'Login email terhubung ke Supabase.'
                      : 'Data keuangan tetap tersimpan lokal di perangkat ini.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(
                    color: palette.textDisabled,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  palette.background,
                  Color.alphaBlend(
                    palette.primary.withValues(alpha: 0.08),
                    palette.background,
                  ),
                  palette.background,
                ],
              ),
            ),
          ),
          Positioned(
            top: -120,
            right: -80,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.primary.withValues(alpha: 0.10),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -90,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.income.withValues(alpha: 0.08),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.palette, this.size = 52});

  final AppPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.asset(
        'assets/branding/logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: palette.primary.withValues(alpha: 0.16),
          child: Icon(
            Icons.account_balance_wallet,
            color: palette.primary,
            size: size * 0.52,
          ),
        ),
      ),
    );
  }
}

class _CompactBrand extends StatelessWidget {
  const _CompactBrand({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        _BrandMark(palette: palette, size: 56),
        const SizedBox(height: AppSpacing.md),
        Text(tr('Finora'), style: text.headlineLarge),
        const SizedBox(height: 2),
        Text(
          'Catat keuangan pribadi dengan rapi.',
          style: text.bodySmall?.copyWith(color: palette.textSecondary),
        ),
      ],
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const features = [
      (Icons.monitor_heart_outlined, 'Pantau saldo, pemasukan, dan pengeluaran'),
      (Icons.widgets_outlined, 'Widget layar utama dengan tombol catat cepat'),
      (Icons.insights_outlined, 'Laporan, grafik, anggaran, dan target tabungan'),
      (Icons.lock_outline, 'Data tersimpan lokal dan bisa dikunci PIN'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xxxl,
        AppSpacing.xxl,
        AppSpacing.xxl,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              _BrandMark(palette: palette, size: 56),
              const SizedBox(width: AppSpacing.md),
              Text(tr('Finora'), style: text.displaySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Keuangan pribadi yang tenang, rapi, dan selalu terlihat.',
            style: text.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Masuk untuk melanjutkan mencatat transaksi, memantau dompet, '
            'dan membaca laporan keuanganmu.',
            style: text.bodyLarge?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xxl),
          for (final feature in features) ...[
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: Icon(feature.$1, size: 19, color: palette.primary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    feature.$2,
                    style: text.bodyMedium?.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          const Spacer(),
          Text(
            'Privat · Offline-first · Finora',
            style: text.bodySmall?.copyWith(color: palette.textDisabled),
          ),
        ],
      ),
    );
  }
}
