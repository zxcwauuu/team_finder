part of '../main.dart';

class _AuthScreen extends StatefulWidget {
  const _AuthScreen({required this.onAuthenticated, super.key});

  final VoidCallback onAuthenticated;

  @override
  State<_AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<_AuthScreen> {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final codeController = TextEditingController();
  var isLogin = true;
  var submitting = false;
  var resending = false;
  String? pendingEmail;
  int resendCountdown = 0;
  Timer? _resendTimer;
  String? errorMessage;
  String? infoMessage;

  @override
  void dispose() {
    _resendTimer?.cancel();
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    codeController.dispose();
    super.dispose();
  }

  void _startResendCountdown(int seconds) {
    _resendTimer?.cancel();
    final initial = seconds > 0 ? seconds : 0;
    setState(() => resendCountdown = initial);
    if (initial == 0) return;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (resendCountdown <= 1) {
        timer.cancel();
        setState(() => resendCountdown = 0);
      } else {
        setState(() => resendCountdown--);
      }
    });
  }

  void _cancelVerification() {
    _resendTimer?.cancel();
    setState(() {
      pendingEmail = null;
      resendCountdown = 0;
      codeController.clear();
      errorMessage = null;
      infoMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final verifying = pendingEmail != null;
    final titleText = verifying
        ? 'Подтверди email'
        : (isLogin ? 'С возвращением' : 'Создай аккаунт');
    final subtitleText = verifying
        ? 'Мы отправили 6-значный код на $pendingEmail'
        : (isLogin
            ? 'Войди, чтобы найти свою команду.'
            : 'Собирай команды для идей, которые важны.');
    final primaryButtonLabel =
        verifying ? 'Подтвердить' : (isLogin ? 'Войти' : 'Зарегистрироваться');
    final modeKey = verifying ? 'verify' : (isLogin ? 'login' : 'register');

    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _BrandWordmark(),
                const SizedBox(height: 30),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.12),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Text(
                    titleText,
                    key: ValueKey('title-$modeKey'),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: Align(
                    key: ValueKey('subtitle-$modeKey-${pendingEmail ?? ''}'),
                    alignment: Alignment.centerLeft,
                    child: Text(subtitleText),
                  ),
                ),
                const SizedBox(height: 28),
                if (verifying)
                  TextFormField(
                    controller: codeController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Код из письма',
                      prefixIcon: Icon(Icons.pin_outlined),
                      filled: true,
                    ),
                    validator: (value) {
                      final trimmed = value?.trim() ?? '';
                      if (trimmed.isEmpty) return 'Введи 6-значный код';
                      if (trimmed.length != 6) {
                        return 'Код должен состоять из 6 цифр';
                      }
                      return null;
                    },
                  )
                else ...[
                  AnimatedSize(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    child: isLogin
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _authField(
                                nameController, 'Имя', Icons.person_outline),
                          ),
                  ),
                  _authField(emailController, 'Email', Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress),
                  const SizedBox(height: 12),
                  _authField(passwordController, 'Пароль', Icons.lock_outline,
                      obscureText: true),
                ],
                if (infoMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(infoMessage!,
                      style: Theme.of(context).textTheme.bodyMedium),
                ],
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(errorMessage!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: submitting ? null : _submit,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: submitting
                          ? const SizedBox(
                              key: ValueKey('auth-progress'),
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: _TF.background, strokeWidth: 2.2),
                            )
                          : Text(
                              primaryButtonLabel,
                              key: ValueKey('auth-label-$modeKey'),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (verifying) ...[
                  Center(
                    child: TextButton(
                      onPressed:
                          (submitting || resending || resendCountdown > 0)
                              ? null
                              : _resendCode,
                      child: Text(resendCountdown > 0
                          ? 'Отправить код повторно ($resendCountdown с)'
                          : 'Отправить код повторно'),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: (submitting || resending)
                          ? null
                          : _cancelVerification,
                      child: const Text('Изменить email'),
                    ),
                  ),
                ] else
                  Center(
                    child: TextButton(
                      onPressed: submitting
                          ? null
                          : () => setState(() {
                                isLogin = !isLogin;
                                errorMessage = null;
                                infoMessage = null;
                              }),
                      child: Text(isLogin
                          ? 'Нет аккаунта? Зарегистрироваться'
                          : 'Уже есть аккаунт? Войти'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Scaffold(
        body: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
      return Row(children: [
        if (constraints.maxWidth >= 1000)
          const Expanded(child: _AuthBrandPanel()),
        Expanded(child: form),
      ]);
    })));
  }

  TextFormField _authField(
      TextEditingController controller, String label, IconData icon,
      {bool obscureText = false, TextInputType? keyboardType}) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      decoration: InputDecoration(
          labelText: label, prefixIcon: Icon(icon), filled: true),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Заполни поле';
        }
        if (label == 'Пароль' && value.length < 8) return 'Минимум 8 символов';
        return null;
      },
    );
  }

  Future<void> _submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      submitting = true;
      errorMessage = null;
      infoMessage = null;
    });
    try {
      if (pendingEmail != null) {
        await AuthService.instance.verifyRegistration(
          email: pendingEmail!,
          code: codeController.text.trim(),
        );
        _resendTimer?.cancel();
        if (mounted) widget.onAuthenticated();
      } else if (isLogin) {
        await AuthService.instance.login(
            email: emailController.text.trim(),
            password: passwordController.text);
        if (mounted) widget.onAuthenticated();
      } else {
        final challenge = await AuthService.instance.register(
          email: emailController.text.trim(),
          password: passwordController.text,
          displayName: nameController.text.trim(),
        );
        if (mounted) {
          setState(() {
            pendingEmail = challenge.email;
            codeController.clear();
            errorMessage = null;
            infoMessage = null;
          });
          _startResendCountdown(challenge.resendAfterSeconds);
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => errorMessage = _describeError(error));
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _resendCode() async {
    final email = pendingEmail;
    if (email == null) return;
    setState(() {
      resending = true;
      errorMessage = null;
      infoMessage = null;
    });
    try {
      final challenge =
          await AuthService.instance.resendRegistrationCode(email: email);
      if (mounted) {
        setState(() {
          infoMessage = 'Новый код отправлен на ${challenge.email}';
        });
        _startResendCountdown(challenge.resendAfterSeconds);
      }
    } catch (error) {
      if (mounted) {
        setState(() => errorMessage = _describeError(error));
      }
    } finally {
      if (mounted) setState(() => resending = false);
    }
  }

  String _describeError(Object error) {
    if (error is ApiException) return error.message;
    if (error is TimeoutException) {
      return 'Сервер не ответил вовремя. Попробуй ещё раз.';
    }
    if (error is http.ClientException) {
      return 'Проверь соединение и попробуй ещё раз.';
    }
    if (error is StateError) return error.message;
    final text = error.toString();
    final isTls = text.contains('HandshakeException') ||
        text.contains('TlsException') ||
        text.contains('CERTIFICATE_VERIFY_FAILED');
    return isTls
        ? 'Ошибка SSL/TLS-соединения. Проверь дату на ПК, антивирус или VPN.'
        : 'Не удалось выполнить запрос: $text';
  }
}
