part of '../main.dart';

class ProjectDetailsScreen extends StatefulWidget {
  const ProjectDetailsScreen({
    required this.project,
    this.onProjectChanged,
    super.key,
  });

  final Project project;
  final VoidCallback? onProjectChanged;

  @override
  State<ProjectDetailsScreen> createState() => _ProjectDetailsScreenState();
}

class _ProjectDetailsScreenState extends State<ProjectDetailsScreen> {
  final _api = ProjectApi();
  late Project _project;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _project = widget.project;
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  Future<void> _editProject() async {
    final updated = await _showMembershipDialog<Project>(
      context: context,
      barrierDismissible: false,
      child: _EditProjectDialog(project: _project),
    );
    if (!mounted || updated == null) return;
    setState(() => _project = updated);
    widget.onProjectChanged?.call();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Проект обновлён')));
  }

  Future<void> _toggleStatus() async {
    setState(() => _busy = true);
    try {
      final nextStatus = _project.isClosed ? 'OPEN' : 'CLOSED';
      final updated =
          await _api.updateProjectStatus(id: _project.id, status: nextStatus);
      if (!mounted) return;
      setState(() {
        _project = updated;
        _busy = false;
      });
      widget.onProjectChanged?.call();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(updated.isClosed
              ? 'Набор в проект закрыт'
              : 'Набор в проект открыт')));
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is ApiException
              ? error.message
              : 'Не удалось изменить статус проекта')));
    }
  }

  Future<void> _deleteProject() async {
    final confirmed = await _confirmActionDialog(
      context,
      title: 'Удалить проект?',
      body:
          'Проект «${_project.title}» и все заявки к нему будут удалены. Участники команды получат уведомление.',
      confirmLabel: 'Удалить',
      destructive: true,
    );
    if (!mounted || !confirmed) return;
    setState(() => _busy = true);
    try {
      await _api.deleteProject(_project.id);
      if (!mounted) return;
      widget.onProjectChanged?.call();
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Проект удалён')));
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is ApiException
              ? error.message
              : 'Не удалось удалить проект')));
    }
  }

  Future<void> _withdrawApplication() async {
    final applicationId = _project.myApplicationId;
    if (applicationId == null) return;
    final confirmed = await _confirmActionDialog(
      context,
      title: 'Отозвать заявку?',
      body: 'Заявка на проект «${_project.title}» будет удалена.',
      confirmLabel: 'Отозвать',
      destructive: true,
    );
    if (!mounted || !confirmed) return;
    setState(() => _busy = true);
    try {
      await _api.withdrawApplication(applicationId);
      if (!mounted) return;
      setState(() {
        _project = _project.copyWith(
          myApplicationId: null,
          myApplicationStatus: null,
        );
        _busy = false;
      });
      widget.onProjectChanged?.call();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Заявка отозвана')));
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is ApiException
              ? error.message
              : 'Не удалось отозвать заявку')));
    }
  }

  void _applyLeftState() {
    setState(() {
      _project = _project.copyWith(
        currentMembers:
            _project.currentMembers > 1 ? _project.currentMembers - 1 : 1,
        myApplicationStatus: 'LEFT',
      );
    });
    widget.onProjectChanged?.call();
    unawaited(_refreshProject());
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Ты покинул команду')));
  }

  Future<void> _leaveTeam() async {
    final applicationId = _project.myApplicationId;
    if (applicationId == null) return;
    final changed = await _showMembershipDialog<bool>(
      context: context,
      barrierDismissible: false,
      child: _MembershipReasonDialog(
        title: 'Покинуть команду?',
        subject: _project.title,
        submit: (reason) => _api.leaveTeam(applicationId, reason),
      ),
    );
    if (!mounted || changed != true) return;
    _applyLeftState();
  }

  Future<void> _refreshProject() async {
    try {
      final updated = await _api.getProject(_project.id);
      if (mounted) {
        setState(() => _project = updated);
      }
    } catch (_) {
      // Keep current state if transient refresh fails.
    }
  }

  Future<void> _openMembers({required bool isOwner}) async {
    final left = await _showMembershipDialog<bool>(
      context: context,
      child: _TeamMembersDialog(
        projectId: _project.id,
        projectTitle: _project.title,
        ownerName: isOwner
            ? (AuthService.instance.session?.user.displayName ??
                _project.author)
            : _project.author,
        isOwner: isOwner,
        leaveApplicationId: isOwner ? null : _project.myApplicationId,
        onMembershipChanged: isOwner
            ? () {
                widget.onProjectChanged?.call();
                unawaited(_refreshProject());
              }
            : null,
      ),
    );
    if (!mounted || left != true) return;
    _applyLeftState();
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = _project.ownerId != null &&
        _project.ownerId == AuthService.instance.session?.user.id;
    final statusLabel = _project.displayStatus;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back)),
      ),
      body: Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(19),
                    decoration: BoxDecoration(
                        color: _TF.surface,
                        borderRadius: BorderRadius.circular(21)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(_project.type,
                                  style: const TextStyle(
                                      color: Color(0xFFC8F169),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500)),
                            ),
                            _StatusBadge(
                              label: statusLabel,
                              active: statusLabel == 'Открыт',
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(_project.title,
                            style: const TextStyle(
                                color: _TF.text,
                                fontSize: 36,
                                fontWeight: FontWeight.w500,
                                height: 1.08)),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.location_on_outlined,
                                      size: 14, color: Color(0xFFBBBBBB)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(_project.location,
                                        style: const TextStyle(
                                            color: Color(0xFFBBBBBB),
                                            fontSize: 12)),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                                _project.deadline != null
                                    ? 'до ${_project.deadline}'
                                    : 'Без дедлайна',
                                style: const TextStyle(
                                    color: Color(0xFFBBBBBB), fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const _DetailSectionTitle(title: 'О проекте'),
                  Text(_project.description,
                      style: const TextStyle(color: _TF.muted, height: 1.45)),
                  const Divider(height: 36),
                  const _DetailSectionTitle(title: 'Нам нужны'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _project.skills
                        .map((skill) => Chip(
                            label: Text(skill),
                            labelStyle: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w500),
                            backgroundColor: _TF.elevated,
                            side: BorderSide.none))
                        .toList(),
                  ),
                  const SizedBox(height: 18),
                  _DetailRow(label: 'Команда', value: _project.members),
                  const Divider(height: 36),
                  const _DetailSectionTitle(title: 'Команда'),
                  Row(
                    children: [
                      CircleAvatar(
                          backgroundColor: _TF.elevated,
                          foregroundColor: _TF.text,
                          child: Text(_project.author
                              .trim()
                              .split(RegExp(r'\s+'))
                              .where((part) => part.isNotEmpty)
                              .map((part) => part[0])
                              .take(2)
                              .join())),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Автор проекта: ${_project.author}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500))),
                    ],
                  ),
                  const SizedBox(height: 28),
                  if (_project.ownerId == null)
                    const Text('У проекта нет владельца. Заявки недоступны',
                        style: TextStyle(color: _TF.muted))
                  else if (isOwner)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Это твой проект',
                            style: TextStyle(color: _TF.muted)),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _busy ? null : _editProject,
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Редактировать'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : _toggleStatus,
                              icon: Icon(_project.isClosed
                                  ? Icons.lock_open_outlined
                                  : Icons.lock_outline),
                              label: Text(_project.isClosed
                                  ? 'Открыть набор'
                                  : 'Закрыть набор'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _openMembers(isOwner: true),
                              icon: const Icon(Icons.group_outlined),
                              label: const Text('Участники'),
                            ),
                            TextButton.icon(
                              onPressed: _busy ? null : _deleteProject,
                              style: TextButton.styleFrom(
                                  foregroundColor: _TF.danger),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Удалить'),
                            ),
                          ],
                        ),
                      ],
                    )
                  else if (_project.myApplicationStatus == 'PENDING')
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Заявка на рассмотрении',
                            style: TextStyle(color: _TF.lime)),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _busy ? null : _withdrawApplication,
                          child: const Text('Отозвать заявку'),
                        ),
                      ],
                    )
                  else if (_project.myApplicationStatus == 'ACCEPTED')
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Ты в команде',
                            style: TextStyle(color: _TF.lime)),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _openMembers(isOwner: false),
                              icon: const Icon(Icons.group_outlined),
                              label: const Text('Команда'),
                            ),
                            if (_project.myApplicationId != null)
                              TextButton.icon(
                                onPressed: _busy ? null : _leaveTeam,
                                style: TextButton.styleFrom(
                                    foregroundColor: _TF.danger),
                                icon: const Icon(Icons.logout),
                                label: const Text('Покинуть команду'),
                              ),
                          ],
                        ),
                      ],
                    )
                  else if (_project.myApplicationStatus != null)
                    Text(
                      switch (_project.myApplicationStatus) {
                        'REJECTED' => 'Заявка отклонена',
                        'LEFT' => 'Ты покинул команду',
                        'REMOVED' => 'Тебя исключили из команды',
                        _ => 'Заявка уже отправлена',
                      },
                      style: const TextStyle(color: _TF.muted),
                    )
                  else if (_project.isClosed)
                    const Text('Набор в проект закрыт',
                        style: TextStyle(color: _TF.muted))
                  else if (_project.isFull)
                    const Text('Команда набрана',
                        style: TextStyle(color: _TF.muted))
                  else
                    FilledButton(
                      onPressed: () async {
                        final created = await showModalBottomSheet<Application>(
                            context: context,
                            showDragHandle: true,
                            isScrollControlled: true,
                            constraints: BoxConstraints(
                                maxHeight:
                                    MediaQuery.sizeOf(context).height * 0.9),
                            builder: (_) =>
                                _ApplicationSheet(projectId: _project.id));
                        if (!mounted || created == null) return;
                        setState(() {
                          _project = _project.copyWith(
                            myApplicationId: created.id,
                            myApplicationStatus: created.status,
                          );
                        });
                        widget.onProjectChanged?.call();
                      },
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50)),
                      child: const Text('Подать заявку'),
                    ),
                ],
              ))),
    );
  }
}

class _DetailSectionTitle extends StatelessWidget {
  const _DetailSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
      );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Expanded(
              child: Text(label, style: const TextStyle(color: _TF.muted))),
          const SizedBox(width: 12),
          Expanded(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w500)))
        ]),
      );
}

class _ApplicationSheet extends StatefulWidget {
  const _ApplicationSheet({required this.projectId});

  final int projectId;

  @override
  State<_ApplicationSheet> createState() => _ApplicationSheetState();
}

class _ApplicationSheetState extends State<_ApplicationSheet> {
  final formKey = GlobalKey<FormState>();
  final _api = ProjectApi();
  late final TextEditingController aboutController;
  late final TextEditingController skillsController;
  late final TextEditingController contactsController;
  var submitting = false;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.session?.user;
    aboutController = TextEditingController(
        text: _clipRunes(user?.about ?? '', _storedTextLimit));
    skillsController = TextEditingController(
        text:
            _clipRunes(user?.skills.join(', ') ?? '', _applicationSkillsLimit));
    contactsController = TextEditingController(
        text: _clipRunes(user?.contacts ?? '', _storedTextLimit));
  }

  @override
  void dispose() {
    aboutController.dispose();
    skillsController.dispose();
    contactsController.dispose();
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
        child: Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Расскажи о себе',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            const Text(
                'Автор проекта поймёт, чем ты можешь быть полезен команде.',
                style: TextStyle(color: _TF.muted)),
            const SizedBox(height: 18),
            TextFormField(
                controller: aboutController,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Коротко о себе', filled: true),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Расскажи немного о себе'
                    : _storedTextLengthError(value)),
            const SizedBox(height: 12),
            TextFormField(
                controller: skillsController,
                decoration: InputDecoration(
                    labelText: 'Твои навыки',
                    suffix:
                        _inputLength(skillsController, _applicationSkillsLimit),
                    filled: true),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Укажи хотя бы один навык'
                    : _storedTextLengthError(value, _applicationSkillsLimit)),
            const SizedBox(height: 12),
            TextFormField(
                controller: contactsController,
                decoration: const InputDecoration(
                    labelText: 'Для связи',
                    hintText: 'Telegram, email или телефон',
                    helperText: 'Контакты увидит владелец проекта',
                    filled: true),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Укажи контакты для связи'
                    : _storedTextLengthError(value)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setState(() => submitting = true);
                      Application? created;
                      String? errorMessage;
                      try {
                        created = await _api.createApplication(
                          projectId: widget.projectId,
                          about: aboutController.text,
                          skills: skillsController.text.trim(),
                          contacts: contactsController.text.trim(),
                        );
                      } on TimeoutException {
                        errorMessage =
                            'Сервер не ответил вовремя. Проверь заявки в профиле перед повторной отправкой.';
                      } on ApiException catch (error) {
                        errorMessage = error.message;
                      }
                      if (!context.mounted) return;
                      setState(() => submitting = false);
                      if (created == null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(errorMessage ??
                                'Не удалось отправить заявку')));
                        return;
                      }
                      Navigator.of(context).pop(created);
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Заявка отправлена')));
                    },
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50)),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: submitting
                    ? const SizedBox(
                        key: ValueKey('application-progress'),
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            color: _TF.background, strokeWidth: 2.2),
                      )
                    : const Text(
                        'Отправить заявку',
                        key: ValueKey('application-label'),
                      ),
              ),
            ),
          ],
        ),
      ),
    ));
  }
}
