part of '../main.dart';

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
  late final TextEditingController contactsController;
  final _membershipApi = ProjectApi();
  var saving = false;
  Future<List<Project>>? projectsFuture;
  Future<List<Application>>? applicationsFuture;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.session?.user;
    displayNameController =
        TextEditingController(text: user?.displayName ?? '');
    aboutController = TextEditingController(text: user?.about ?? '');
    skillsController =
        TextEditingController(text: user?.skills.join(', ') ?? '');
    contactsController = TextEditingController(text: user?.contacts ?? '');
    if (widget.active) {
      _loadActivity();
    }
  }

  void _loadActivity() {
    projectsFuture = _membershipApi.getMyProjects();
    applicationsFuture = _membershipApi.getMyApplications();
  }

  void _reloadActivity() {
    setState(_loadActivity);
    AuthService.instance.refreshProfile();
  }

  void _membershipChanged() {
    _reloadActivity();
    widget.onMembershipChanged();
  }

  List<String> _parseProfileSkills(String value) => value
      .split(',')
      .map((skill) => skill.trim())
      .where((skill) => skill.isNotEmpty)
      .toSet()
      .toList();

  Future<void> _editProject(Project project) async {
    final updated = await _showMembershipDialog<Project>(
      context: context,
      barrierDismissible: false,
      child: _EditProjectDialog(project: project),
    );
    if (!mounted || updated == null) return;
    _membershipChanged();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Проект обновлён')));
  }

  Future<void> _toggleProjectStatus(Project project) async {
    try {
      final nextStatus = project.isClosed ? 'OPEN' : 'CLOSED';
      final updated = await _membershipApi.updateProjectStatus(
          id: project.id, status: nextStatus);
      if (!mounted) return;
      _membershipChanged();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(updated.isClosed
              ? 'Набор в проект закрыт'
              : 'Набор в проект открыт')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is ApiException
              ? error.message
              : 'Не удалось изменить статус проекта')));
    }
  }

  Future<void> _deleteProject(Project project) async {
    final confirmed = await _confirmActionDialog(
      context,
      title: 'Удалить проект?',
      body:
          'Проект «${project.title}» и все заявки к нему будут удалены. Участники команды получат уведомление.',
      confirmLabel: 'Удалить',
      destructive: true,
    );
    if (!mounted || !confirmed) return;
    try {
      await _membershipApi.deleteProject(project.id);
      if (!mounted) return;
      _membershipChanged();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Проект удалён')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is ApiException
              ? error.message
              : 'Не удалось удалить проект')));
    }
  }

  Future<void> _withdrawApplication(Application application) async {
    final confirmed = await _confirmActionDialog(
      context,
      title: 'Отозвать заявку?',
      body: 'Заявка на проект «${application.projectTitle}» будет удалена.',
      confirmLabel: 'Отозвать',
      destructive: true,
    );
    if (!mounted || !confirmed) return;
    try {
      await _membershipApi.withdrawApplication(application.id);
      if (!mounted) return;
      _membershipChanged();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Заявка отозвана')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is ApiException
              ? error.message
              : 'Не удалось отозвать заявку')));
    }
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
    if (mounted && changed == true) {
      _membershipChanged();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Ты покинул команду')));
    }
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
    contactsController.dispose();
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
              decoration: InputDecoration(
                labelText: 'Имя',
                suffix: _inputLength(displayNameController, _storedTextLimit),
                filled: true,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Заполни имя'
                  : _storedTextLengthError(value),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: aboutController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'О себе',
                suffix: _inputLength(aboutController, _projectDescriptionLimit),
                filled: true,
              ),
              validator: (value) =>
                  _storedTextLengthError(value, _projectDescriptionLimit),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: skillsController,
              decoration: const InputDecoration(
                  labelText: 'Навыки',
                  hintText: 'Figma, Dart, UX research',
                  filled: true),
              validator: (value) {
                final skills = _parseProfileSkills(value ?? '');
                if (skills.length > _profileSkillsLimit) {
                  return 'До $_profileSkillsLimit навыков';
                }
                if (skills.any((s) => s.runes.length > _projectSkillLimit)) {
                  return 'До $_projectSkillLimit символов на навык';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: contactsController,
              decoration: const InputDecoration(
                  labelText: 'Контакты',
                  hintText: 'Telegram, email или телефон',
                  helperText:
                      'Увидят принятые участники твоих проектов (по умолчанию используется email)',
                  filled: true),
              validator: (value) => _storedTextLengthError(value),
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
                if (projectsFuture == null) return const SizedBox.shrink();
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
                            _ProjectCard(
                              project: project,
                              onChanged: _membershipChanged,
                            ),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                TextButton.icon(
                                  icon: const Icon(Icons.group_outlined),
                                  label: const Text('Участники'),
                                  onPressed: () => _showMembershipDialog<void>(
                                    context: context,
                                    child: _TeamMembersDialog(
                                      projectId: project.id,
                                      projectTitle: project.title,
                                      ownerName: AuthService.instance.session
                                              ?.user.displayName ??
                                          project.author,
                                      ownerContacts: AuthService
                                          .instance.session?.user.contacts,
                                      isOwner: true,
                                      onMembershipChanged: _membershipChanged,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  icon: const Icon(Icons.edit_outlined),
                                  label: const Text('Редактировать'),
                                  onPressed: () => _editProject(project),
                                ),
                                TextButton.icon(
                                  icon: Icon(project.isClosed
                                      ? Icons.lock_open_outlined
                                      : Icons.lock_outline),
                                  label: Text(project.isClosed
                                      ? 'Открыть набор'
                                      : 'Закрыть набор'),
                                  onPressed: () =>
                                      _toggleProjectStatus(project),
                                ),
                                TextButton.icon(
                                  icon: const Icon(Icons.delete_outline),
                                  label: const Text('Удалить'),
                                  style: TextButton.styleFrom(
                                      foregroundColor: _TF.danger),
                                  onPressed: () => _deleteProject(project),
                                ),
                              ],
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
                if (applicationsFuture == null) return const SizedBox.shrink();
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
                              onWithdraw: application.status == 'PENDING'
                                  ? () => _withdrawApplication(application)
                                  : null,
                              onViewTeam: application.status == 'ACCEPTED'
                                  ? () async {
                                      final left =
                                          await _showMembershipDialog<bool>(
                                        context: context,
                                        child: _TeamMembersDialog(
                                          projectId: application.projectId,
                                          projectTitle:
                                              application.projectTitle,
                                          ownerName: application.ownerName ??
                                              'Владелец проекта',
                                          ownerContacts:
                                              application.ownerContacts,
                                          isOwner: false,
                                          leaveApplicationId: application.id,
                                        ),
                                      );
                                      if (!context.mounted || left != true) {
                                        return;
                                      }
                                      _membershipChanged();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content:
                                                  Text('Ты покинул команду')));
                                    }
                                  : null,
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
        skills: _parseProfileSkills(skillsController.text),
        contacts: contactsController.text.trim(),
      );
    } on TimeoutException {
      errorMessage = 'Сервер не ответил вовремя. Попробуй ещё раз.';
    } on Exception catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
    }
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage ?? 'Профиль сохранён')));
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
