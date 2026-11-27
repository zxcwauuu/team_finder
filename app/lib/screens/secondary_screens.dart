part of '../main.dart';

class _RequestsScreen extends StatefulWidget {
  const _RequestsScreen();

  @override
  State<_RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<_RequestsScreen> {
  late Future<List<Application>> applicationsFuture;

  @override
  void initState() {
    super.initState();
    applicationsFuture = ProjectApi().getApplications();
  }

  void reload() {
    setState(() => applicationsFuture = ProjectApi().getApplications());
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      eyebrow: 'МОИ ПРОЕКТЫ',
      title: 'Заявки',
      child: FutureBuilder<List<Application>>(
        future: applicationsFuture,
        builder: (context, snapshot) {
          final applications = snapshot.data ?? const <Application>[];
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: _TeamFinderLoader(compact: true));
          }
          if (snapshot.hasError) {
            return _EmptyState(
              message: 'Не удалось загрузить заявки',
              hint: 'Проверь соединение и попробуй ещё раз.',
              onRetry: reload,
            );
          }
          if (applications.isEmpty) return const _EmptyState();
          return Column(
            children: applications
                .map((application) => _RequestCard(
                      application: application,
                      onStatusChanged: () => setState(() =>
                          applicationsFuture = ProjectApi().getApplications()),
                    ))
                .toList(),
          );
        },
      ),
    );
  }
}

class _CreateProjectScreen extends StatefulWidget {
  const _CreateProjectScreen({required this.onCreated});

  final VoidCallback onCreated;

  @override
  State<_CreateProjectScreen> createState() => _CreateProjectScreenState();
}

class _CreateProjectScreenState extends State<_CreateProjectScreen> {
  final formKey = GlobalKey<FormState>();
  final titleController = TextEditingController();
  final typeController = TextEditingController();
  final descriptionController = TextEditingController();
  final skillsController = TextEditingController();
  final locationController = TextEditingController(text: 'Онлайн');
  var submitting = false;

  @override
  void dispose() {
    titleController.dispose();
    typeController.dispose();
    descriptionController.dispose();
    skillsController.dispose();
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      eyebrow: 'НОВЫЙ ПРОЕКТ',
      title: 'Собери\nсвою команду',
      child: Form(
        key: formKey,
        child: Column(
          children: [
            _requiredField(titleController, 'Название проекта'),
            const SizedBox(height: 12),
            _requiredField(typeController, 'Тип проекта'),
            const SizedBox(height: 12),
            _requiredField(descriptionController, 'Расскажи об идее',
                maxLines: 4),
            const SizedBox(height: 12),
            _requiredField(skillsController, 'Какие навыки нужны?'),
            const SizedBox(height: 18),
            _requiredField(locationController, 'Где проходит проект?'),
            const SizedBox(height: 18),
            FilledButton(
                onPressed: submitting ? null : _submit,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: submitting
                      ? const SizedBox(
                          key: ValueKey('create-progress'),
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : const Text(
                          'Опубликовать проект',
                          key: ValueKey('create-label'),
                        ),
                )),
          ],
        ),
      ),
    );
  }

  TextFormField _requiredField(TextEditingController controller, String label,
      {int maxLines = 1}) {
    return TextFormField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label, filled: true),
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Заполни поле' : null);
  }

  Future<void> _submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => submitting = true);
    Project? project;
    String? errorMessage;
    try {
      project = await ProjectApi().createProject(
        title: titleController.text.trim(),
        type: typeController.text.trim(),
        description: descriptionController.text.trim(),
        skills: skillsController.text
            .split(',')
            .map((skill) => skill.trim())
            .where((skill) => skill.isNotEmpty)
            .toList(),
        location: locationController.text.trim(),
      );
    } on ApiException catch (error) {
      errorMessage = error.message;
    }
    if (!mounted) return;
    setState(() => submitting = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(errorMessage ??
            (project == null
                ? 'Не удалось опубликовать проект'
                : 'Проект опубликован'))));
    if (project != null) {
      formKey.currentState!.reset();
      widget.onCreated();
    }
  }
}

class _ProfileScreen extends StatefulWidget {
  const _ProfileScreen({required this.onLoggedOut});

  final VoidCallback onLoggedOut;

  @override
  State<_ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<_ProfileScreen> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController displayNameController;
  late final TextEditingController aboutController;
  late final TextEditingController skillsController;
  var saving = false;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.session?.user;
    displayNameController =
        TextEditingController(text: user?.displayName ?? '');
    aboutController = TextEditingController(text: user?.about ?? '');
    skillsController =
        TextEditingController(text: user?.skills.join(', ') ?? '');
  }

  @override
  void dispose() {
    displayNameController.dispose();
    aboutController.dispose();
    skillsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.session?.user;
    return _SectionPage(
      eyebrow: 'МОЙ ПРОФИЛЬ',
      title: 'Привет,\n${user?.displayName ?? 'Анна'}',
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProfileHeader(),
            const SizedBox(height: 22),
            TextFormField(
              controller: displayNameController,
              decoration: const InputDecoration(labelText: 'Имя', filled: true),
              validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Заполни имя' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: aboutController,
              maxLines: 4,
              decoration:
                  const InputDecoration(labelText: 'О себе', filled: true),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: skillsController,
              decoration: const InputDecoration(
                  labelText: 'Навыки',
                  hintText: 'Figma, Dart, UX research',
                  filled: true),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: saving ? null : _save,
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2))
                  : const Text('Сохранить профиль'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                await AuthService.instance.logout();
                widget.onLoggedOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Выйти из аккаунта'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => saving = true);
    String? errorMessage;
    try {
      await AuthService.instance.updateProfile(
        displayName: displayNameController.text.trim(),
        about: aboutController.text.trim(),
        skills: skillsController.text
            .split(',')
            .map((skill) => skill.trim())
            .where((skill) => skill.isNotEmpty)
            .toSet()
            .toList(),
      );
    } on Exception catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
    }
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage ?? 'Профиль сохранён')));
  }
}

class _SectionPage extends StatelessWidget {
  const _SectionPage(
      {required this.eyebrow, required this.title, required this.child});

  final String eyebrow;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 100),
        children: [
          Text(eyebrow, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          Text(title, style: Theme.of(context).textTheme.displaySmall),
          const SizedBox(height: 24),
          child,
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard(
      {required this.application, required this.onStatusChanged});

  final Application application;
  final VoidCallback onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      leading: const CircleAvatar(
          backgroundColor: Color(0xFFC8F169), child: Text('АС')),
      title: Text(application.applicant),
      subtitle: Text('${application.skills}\n${application.about}'),
      isThreeLine: true,
      trailing: application.status == 'PENDING'
          ? PopupMenuButton<String>(
              onSelected: (status) async {
                var updated = false;
                String? errorMessage;
                try {
                  updated = await ProjectApi().updateApplicationStatus(
                      id: application.id, status: status);
                } on ApiException catch (error) {
                  errorMessage = error.message;
                }
                if (!context.mounted) return;
                if (updated) {
                  onStatusChanged();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(errorMessage ??
                          'Не удалось изменить статус заявки')));
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'ACCEPTED', child: Text('Принять')),
                PopupMenuItem(value: 'REJECTED', child: Text('Отклонить')),
              ],
            )
          : Text(application.status),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(
      {this.message = 'Здесь появятся твои заявки',
      this.hint = 'Найди проект в ленте и подай заявку.',
      this.onRetry});

  final String message;
  final String hint;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE5E5E1)),
          borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        const Icon(Icons.inbox_outlined, size: 32),
        const SizedBox(height: 8),
        Text(message),
        Text(hint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF737373))),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('Повторить'))
      ]),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader();

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.session?.user;
    final name = user?.displayName ?? 'Анна Смирнова';
    final initials =
        name.trim().split(RegExp(r'\s+')).map((part) => part[0]).take(2).join();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE5E5E1)),
          borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        CircleAvatar(
            radius: 31,
            backgroundColor: Color(0xFFC8F169),
            child:
                Text(initials, style: TextStyle(fontWeight: FontWeight.w800))),
        const SizedBox(width: 13),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const Text('Пользователь TeamFinder',
              style: TextStyle(color: Color(0xFF737373)))
        ])
      ]),
    );
  }
}
