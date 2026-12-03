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
  var isLogin = true;
  var submitting = false;
  String? errorMessage;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                    isLogin ? 'С возвращением' : 'Создай аккаунт',
                    key: ValueKey(isLogin),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: Align(
                    key: ValueKey('subtitle-$isLogin'),
                    alignment: Alignment.centerLeft,
                    child: Text(isLogin
                        ? 'Войди, чтобы найти свою команду.'
                        : 'Собирай команды для идей, которые важны.'),
                  ),
                ),
                const SizedBox(height: 28),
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
                              isLogin ? 'Войти' : 'Зарегистрироваться',
                              key: ValueKey('auth-label-$isLogin'),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: submitting
                        ? null
                        : () => setState(() {
                              isLogin = !isLogin;
                              errorMessage = null;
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
    });
    try {
      if (isLogin) {
        await AuthService.instance.login(
            email: emailController.text.trim(),
            password: passwordController.text);
      } else {
        await AuthService.instance.register(
          email: emailController.text.trim(),
          password: passwordController.text,
          displayName: nameController.text.trim(),
        );
      }
      if (mounted) widget.onAuthenticated();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => errorMessage = error.message);
      }
    } on TimeoutException {
      if (mounted) {
        setState(() =>
            errorMessage = 'Сервер не ответил вовремя. Попробуй ещё раз.');
      }
    } on http.ClientException {
      if (mounted) {
        setState(() => errorMessage = 'Проверь соединение и попробуй ещё раз.');
      }
    } on StateError catch (error) {
      if (mounted) {
        setState(() => errorMessage = error.message);
      }
    } catch (error) {
      if (mounted) {
        final text = error.toString();
        final isTls = text.contains('HandshakeException') ||
            text.contains('TlsException') ||
            text.contains('CERTIFICATE_VERIFY_FAILED');
        setState(() {
          errorMessage = isTls
              ? 'Ошибка SSL/TLS-соединения. Проверь дату на ПК, антивирус или VPN.'
              : 'Не удалось выполнить запрос: $text';
        });
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }
}
