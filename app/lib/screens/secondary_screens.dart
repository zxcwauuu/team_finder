part of '../main.dart';

class _RequestsScreen extends StatefulWidget {
  const _RequestsScreen({required this.active, required this.onStatusChanged});

  final bool active;
  final VoidCallback onStatusChanged;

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

  @override
  void didUpdateWidget(covariant _RequestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) reload();
  }

  void reload() {
    setState(() {
      applicationsFuture = ProjectApi().getApplications();
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      eyebrow: 'Команда / Отклики',
      title: 'Входящие заявки',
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
          if (applications.isEmpty) {
            return const _EmptyState(
              message: 'Входящих заявок пока нет',
              hint: 'Здесь появятся отклики на твои проекты.',
            );
          }
          return Column(
            children: applications
                .map((application) => Card(
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: _RequestCard(
                          application: application,
                          onStatusChanged: () {
                            reload();
                            widget.onStatusChanged();
                          },
                        ))))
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
  final maxMembersController = TextEditingController(text: '4');
  var submitting = false;

  @override
  void dispose() {
    titleController.dispose();
    typeController.dispose();
    descriptionController.dispose();
    skillsController.dispose();
    locationController.dispose();
    maxMembersController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      eyebrow: 'Проекты / Публикация',
      title: 'Собери\nсвою команду',
      child: Form(
        key: formKey,
        child: Column(
          children: [
            _requiredField(titleController, 'Название проекта',
                limit: _projectTitleLimit),
            const SizedBox(height: 12),
            _requiredField(typeController, 'Тип проекта',
                limit: _projectTypeLimit),
            const SizedBox(height: 12),
            _requiredField(descriptionController, 'Расскажи об идее',
                maxLines: 4),
            const SizedBox(height: 12),
            TextFormField(
              controller: skillsController,
              decoration: const InputDecoration(
                labelText: 'Какие навыки нужны?',
                hintText:
                    'До $_projectSkillLimit знаков на навык · через запятую',
                filled: true,
              ),
              validator: (value) {
                final skills = _parseSkills(value ?? '');
                if (skills.isEmpty) return 'Заполни поле';
                return skills
                        .any((skill) => skill.runes.length > _projectSkillLimit)
                    ? 'До $_projectSkillLimit символов на навык'
                    : null;
              },
            ),
            const SizedBox(height: 18),
            _requiredField(locationController, 'Где проходит проект?',
                limit: _projectLocationLimit),
            const SizedBox(height: 12),
            TextFormField(
              controller: maxMembersController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Количество участников',
                helperText: 'Включая автора проекта · минимум 2',
                filled: true,
              ),
              validator: (value) {
                final count = int.tryParse(value?.trim() ?? '');
                return count == null || count < 2
                    ? 'Укажи целое число от 2'
                    : null;
              },
            ),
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
                          child: CircularProgressIndicator(
                              color: _TF.background, strokeWidth: 2.2),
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
      {int maxLines = 1, int limit = _storedTextLimit}) {
    return TextFormField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
            labelText: label,
            suffix: limit < _storedTextLimit
                ? _inputLength(controller, limit)
                : null,
            filled: true),
        validator: (value) => value == null || value.trim().isEmpty
            ? 'Заполни поле'
            : _storedTextLengthError(value, limit));
  }

  List<String> _parseSkills(String value) => value
      .split(',')
      .map((skill) => skill.trim())
      .where((skill) => skill.isNotEmpty)
      .toSet()
      .toList();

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
        skills: _parseSkills(skillsController.text),
        location: locationController.text.trim(),
        maxMembers: int.parse(maxMembersController.text.trim()),
      );
    } on TimeoutException {
      errorMessage =
          'Сервер не ответил вовремя. Проверь проекты в профиле перед повторной публикацией.';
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
  const _ProfileScreen({
    required this.onLoggedOut,
    required this.active,
    required this.onMembershipChanged,
  });

  final bool active;
  final VoidCallback onLoggedOut;
  final VoidCallback onMembershipChanged;

  @override
  State<_ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<_ProfileScreen> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController displayNameController;
  late final TextEditingController aboutController;
  late final TextEditingController skillsController;
  final _membershipApi = ProjectApi();
  var saving = false;
  late Future<List<Project>> projectsFuture;
  late Future<List<Application>> applicationsFuture;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.session?.user;
    displayNameController =
        TextEditingController(text: user?.displayName ?? '');
    aboutController = TextEditingController(text: user?.about ?? '');
    skillsController =
        TextEditingController(text: user?.skills.join(', ') ?? '');
    _loadActivity();
  }

  void _loadActivity() {
    projectsFuture = ProjectApi().getMyProjects();
    applicationsFuture = ProjectApi().getMyApplications();
  }

  void _reloadActivity() => setState(_loadActivity);

  void _membershipChanged() {
    _reloadActivity();
    widget.onMembershipChanged();
  }

  Future<void> _leaveTeam(Application application) async {
    final changed = await _showMembershipDialog<bool>(
      context: context,
      barrierDismissible: false,
      child: _MembershipReasonDialog(
        title: 'Покинуть команду?',
        subject: application.projectTitle,
        submit: (reason) => _membershipApi.leaveTeam(application.id, reason),
      ),
    );
    if (mounted && changed == true) _membershipChanged();
  }

  @override
  void didUpdateWidget(covariant _ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _reloadActivity();
  }

  @override
  void dispose() {
    displayNameController.dispose();
    aboutController.dispose();
    skillsController.dispose();
    _membershipApi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      eyebrow: 'Аккаунт / Профиль',
      title: 'Мой профиль',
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
                      child: CircularProgressIndicator(
                          color: _TF.background, strokeWidth: 2.2))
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
            const SizedBox(height: 28),
            TextButton.icon(
              onPressed: _reloadActivity,
              icon: const Icon(Icons.refresh),
              label: const Text('Обновить списки'),
            ),
            const _DetailSectionTitle(title: 'Мои проекты'),
            FutureBuilder<List<Project>>(
              future: projectsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: _TeamFinderLoader(compact: true));
                }
                if (snapshot.hasError) {
                  return _EmptyState(
                      message: 'Не удалось загрузить проекты',
                      hint: 'Попробуй ещё раз.',
                      onRetry: _reloadActivity);
                }
                final projects = snapshot.data ?? const <Project>[];
                if (projects.isEmpty) {
                  return const _EmptyState(
                      message: 'У тебя пока нет проектов',
                      hint: 'Создай проект, чтобы собрать команду.');
                }
                return Column(children: [
                  for (final project in projects)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ProjectCard(project: project),
                            TextButton.icon(
                              icon: const Icon(Icons.group_outlined),
                              label: const Text('Участники'),
                              onPressed: () => _showMembershipDialog<void>(
                                context: context,
                                child: _TeamMembersDialog(
                                  project: project,
                                  onMembershipChanged: _membershipChanged,
                                ),
                              ),
                            ),
                          ],
                        )),
                ]);
              },
            ),
            const _DetailSectionTitle(title: 'Мои заявки'),
            const Text('Этот список виден только тебе',
                style: TextStyle(color: _TF.muted)),
            const SizedBox(height: 12),
            FutureBuilder<List<Application>>(
              future: applicationsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: _TeamFinderLoader(compact: true));
                }
                if (snapshot.hasError) {
                  return _EmptyState(
                      message: 'Не удалось загрузить заявки',
                      hint: 'Попробуй ещё раз.',
                      onRetry: _reloadActivity);
                }
                final applications = snapshot.data ?? const <Application>[];
                if (applications.isEmpty) return const _EmptyState();
                return Column(children: [
                  for (final application in applications)
                    Card(
                        child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: _RequestCard(
                              application: application,
                              canManage: false,
                              onLeave: application.status == 'ACCEPTED'
                                  ? () => _leaveTeam(application)
                                  : null,
                            ))),
                ]);
              },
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
        child: Center(
            child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 800),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
        children: [
          const _BrandWordmark(),
          const SizedBox(height: 32),
          Text(eyebrow, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          Text(title, style: Theme.of(context).textTheme.displaySmall),
          const SizedBox(height: 24),
          child,
        ],
      ),
    )));
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.application,
    this.onStatusChanged,
    this.canManage = true,
    this.onLeave,
  });

  final Application application;
  final VoidCallback? onStatusChanged;
  final bool canManage;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(application.projectTitle,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        if (canManage) Text(application.applicant),
        Text(application.skills),
        const SizedBox(height: 6),
        Text(application.about),
        const SizedBox(height: 8),
        SelectableText(application.contacts.isEmpty
            ? 'Контакты не указаны в старой заявке'
            : 'Для связи: ${application.contacts}'),
        Row(children: [
          Expanded(child: Text(application.statusLabel)),
          if (canManage && application.status == 'PENDING')
            PopupMenuButton<String>(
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
                  onStatusChanged?.call();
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
            ),
        ]),
        if (onLeave != null)
          TextButton(
            onPressed: onLeave,
            child: const Text('Покинуть команду'),
          ),
      ],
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
          border: Border.all(color: _TF.line),
          borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        const Icon(Icons.inbox_outlined, size: 32),
        const SizedBox(height: 8),
        Text(message),
        Text(hint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _TF.muted)),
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
    final name = user?.displayName ?? '';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0])
        .take(2)
        .join();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: _TF.surface,
          border: Border.all(color: _TF.line),
          borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        CircleAvatar(
            radius: 31,
            backgroundColor: _TF.elevated,
            foregroundColor: _TF.text,
            child: initials.isEmpty
                ? const Icon(Icons.person_outline)
                : Text(initials,
                    style: const TextStyle(fontWeight: FontWeight.w500))),
        const SizedBox(width: 13),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name.isEmpty ? 'Профиль' : name,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
          const Text('Пользователь TeamFinder',
              style: TextStyle(color: _TF.muted))
        ]))
      ]),
    );
  }
}
