import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/auth.dart';
import '../../widgets/motion_widgets.dart';

/// Full-screen login page shown when login is active and the user is not
/// signed in yet.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AnimationController _exitController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _exitFade = Tween<double>(begin: 1, end: 0)
      .animate(
        CurvedAnimation(parent: _exitController, curve: Curves.easeInCubic),
      );
  late final Animation<Offset> _exitSlide =
      Tween<Offset>(begin: Offset.zero, end: const Offset(0, -0.06)).animate(
        CurvedAnimation(parent: _exitController, curve: Curves.easeInCubic),
      );

  bool _obscure = true;
  bool _busy = false;
  bool _success = false;
  bool _register = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  Future<void> _submit() async {
    if (_busy || _success) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!AuthService.isValidEmail(email)) {
      setState(() => _error = 'Masukkan alamat email yang valid.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = 'Isi email dan kata sandi.');
      return;
    }
    if (_register && password.length < AuthService.minPasswordLength) {
      setState(
        () => _error =
            'Kata sandi minimal ${AuthService.minPasswordLength} karakter.',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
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

    final reduced = _reduced;
    setState(() => _success = true);
    if (!reduced) {
      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (!mounted) return;
      await _exitController.forward(from: 0);
    }
    if (!mounted) return;
    ref.read(loggedInProvider.notifier).login();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final reduced = _reduced;
    final usesSupabase = ref.watch(authServiceProvider).usesSupabase;

    final title = _success
        ? 'Berhasil!'
        : _register
        ? 'Buat Akun'
        : 'Masuk ke Keuangan';
    final subtitle = _success
        ? 'Membuka data keuanganmu…'
        : _register
        ? 'Daftar dengan email dan kata sandi untuk membuat akun.'
        : usesSupabase
        ? 'Masuk dengan email yang terdaftar.'
        : 'Masukkan email dan kata sandi untuk melanjutkan.';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Material(
        color: palette.background,
        child: FadeTransition(
          opacity: _exitFade,
          child: SlideTransition(
            position: _exitSlide,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: SpringIn(
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(
                            AppRadius.largeCard,
                          ),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StaggeredItem(
                              index: 0,
                              child: Center(
                                child: AnimatedContainer(
                                  duration: reduced
                                      ? Duration.zero
                                      : const Duration(milliseconds: 320),
                                  curve: Curves.easeOutBack,
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color:
                                        (_success
                                                ? palette.income
                                                : palette.primary)
                                            .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(
                                      _success ? 36 : AppRadius.iconContainer,
                                    ),
                                  ),
                                  child: Center(
                                    child: TweenAnimationBuilder<double>(
                                      key: ValueKey(_success),
                                      tween: Tween(
                                        begin: _success && !reduced ? 0.4 : 1,
                                        end: 1,
                                      ),
                                      duration: reduced
                                          ? Duration.zero
                                          : const Duration(milliseconds: 520),
                                      curve: Curves.elasticOut,
                                      builder: (context, scale, child) =>
                                          Transform.scale(
                                            scale: scale,
                                            child: child,
                                          ),
                                      child: AnimatedSwitcher(
                                        duration: reduced
                                            ? Duration.zero
                                            : const Duration(milliseconds: 220),
                                        transitionBuilder: (child, animation) =>
                                            ScaleTransition(
                                              scale: animation,
                                              child: FadeTransition(
                                                opacity: animation,
                                                child: child,
                                              ),
                                            ),
                                        child: _success
                                            ? Icon(
                                                Icons.check_rounded,
                                                key: const ValueKey('check'),
                                                color: palette.income,
                                                size: 34,
                                              )
                                            : Icon(
                                                Icons.lock_outline,
                                                key: const ValueKey('lock'),
                                                color: palette.primary,
                                                size: 30,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            StaggeredItem(
                              index: 1,
                              child: Column(
                                children: [
                                  Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: text.headlineLarge,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    subtitle,
                                    textAlign: TextAlign.center,
                                    style: text.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            StaggeredItem(
                              index: 2,
                              child: TextField(
                                controller: _emailController,
                                autofocus: !reduced,
                                enabled: !_success && !_busy,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                                onChanged: (_) {
                                  if (_error != null || _notice != null) {
                                    setState(() {
                                      _error = null;
                                      _notice = null;
                                    });
                                  }
                                },
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            StaggeredItem(
                              index: 3,
                              child: TextField(
                                controller: _passwordController,
                                enabled: !_success && !_busy,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                decoration: InputDecoration(
                                  labelText: 'Kata sandi',
                                  prefixIcon: const Icon(Icons.key_outlined),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure
                                        ? 'Tampilkan kata sandi'
                                        : 'Sembunyikan kata sandi',
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                    icon: AnimatedSwitcher(
                                      duration: reduced
                                          ? Duration.zero
                                          : const Duration(milliseconds: 180),
                                      transitionBuilder: (child, animation) =>
                                          RotationTransition(
                                            turns: Tween(
                                              begin: 0.75,
                                              end: 1.0,
                                            ).animate(animation),
                                            child: child,
                                          ),
                                      child: Icon(
                                        _obscure
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        key: ValueKey(_obscure),
                                      ),
                                    ),
                                  ),
                                ),
                                onSubmitted: (_) => _submit(),
                              ),
                            ),
                            AnimatedSize(
                              duration: reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.topCenter,
                              child: _error == null && _notice == null
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.md,
                                      ),
                                      child: Text(
                                        _error ?? _notice!,
                                        style: text.bodySmall?.copyWith(
                                          color: _error != null
                                              ? palette.error
                                              : palette.primary,
                                        ),
                                      ),
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            StaggeredItem(
                              index: 4,
                              child: PressableScale(
                                child: FilledButton(
                                  onPressed: _busy || _success ? null : _submit,
                                  child: AnimatedSwitcher(
                                    duration: reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 200),
                                    child: Text(
                                      _success
                                          ? 'Berhasil'
                                          : _busy
                                          ? (_register
                                                ? 'Mendaftar…'
                                                : 'Memeriksa…')
                                          : (_register ? 'Daftar' : 'Masuk'),
                                      key: ValueKey((
                                        _success,
                                        _busy,
                                        _register,
                                      )),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (usesSupabase && !_success) ...[
                              const SizedBox(height: AppSpacing.sm),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => setState(() {
                                        _register = !_register;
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
                            Text(
                              usesSupabase
                                  ? 'Login email terhubung ke Supabase.'
                                  : 'Data keuangan tetap tersimpan lokal di perangkat ini.',
                              textAlign: TextAlign.center,
                              style: text.bodySmall?.copyWith(
                                color: palette.textDisabled,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
