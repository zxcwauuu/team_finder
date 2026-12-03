part of '../main.dart';

Future<T?> _showMembershipDialog<T>({
  required BuildContext context,
  required Widget child,
  bool barrierDismissible = true,
}) =>
    showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (_) => _MembershipDialogSession(child: child),
    );

class _MembershipDialogSession extends StatefulWidget {
  const _MembershipDialogSession({required this.child});

  final Widget child;

  @override
  State<_MembershipDialogSession> createState() =>
      _MembershipDialogSessionState();
}

class _MembershipDialogSessionState extends State<_MembershipDialogSession> {
  @override
  void initState() {
    super.initState();
    AuthService.instance.addListener(_closeAfterLogout);
  }

  void _closeAfterLogout() {
    if (AuthService.instance.session != null) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route);
    }
  }

  @override
  void dispose() {
    AuthService.instance.removeListener(_closeAfterLogout);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _TeamMembersDialog extends StatefulWidget {
  const _TeamMembersDialog({
    required this.projectId,
    required this.projectTitle,
    required this.ownerName,
    this.ownerContacts,
    this.isOwner = true,
    this.leaveApplicationId,
    this.onMembershipChanged,
  });

  final int projectId;
  final String projectTitle;
  final String ownerName;
  final String? ownerContacts;
  final bool isOwner;
  final int? leaveApplicationId;
  final VoidCallback? onMembershipChanged;

  @override
  State<_TeamMembersDialog> createState() => _TeamMembersDialogState();
}

class _TeamMembersDialogState extends State<_TeamMembersDialog> {
  final _api = ProjectApi();
  late Future<List<TeamMember>> _members;

  @override
  void initState() {
    super.initState();
    _members = _api.getTeamMembers(widget.projectId);
  }

  void _reload() {
    setState(() {
      _members = _api.getTeamMembers(widget.projectId);
    });
  }

  Future<void> _remove(TeamMember member) async {
    final changed = await _showMembershipDialog<bool>(
      context: context,
      barrierDismissible: false,
      child: _MembershipReasonDialog(
        title: 'Исключить участника?',
        subject: member.displayName,
        submit: (reason) => _api.removeMember(member.applicationId, reason),
      ),
    );
    if (!mounted || changed != true) return;
    _reload();
    widget.onMembershipChanged?.call();
  }

  Future<void> _leave() async {
    final applicationId = widget.leaveApplicationId;
    if (applicationId == null) return;
    final changed = await _showMembershipDialog<bool>(
      context: context,
      barrierDismissible: false,
      child: _MembershipReasonDialog(
        title: 'Покинуть команду?',
        subject: widget.projectTitle,
        submit: (reason) => _api.leaveTeam(applicationId, reason),
      ),
    );
    if (!mounted || changed != true) return;
    widget.onMembershipChanged?.call();
    Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ownerSubtitle =
        widget.ownerContacts != null && widget.ownerContacts!.trim().isNotEmpty
            ? 'Владелец проекта · ${widget.ownerContacts}'
            : 'Владелец проекта';
    return AlertDialog(
      title: const Text('Участники проекта'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.projectTitle),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(widget.ownerName),
              subtitle: SelectableText(ownerSubtitle),
            ),
            FutureBuilder<List<TeamMember>>(
              future: _members,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: _TeamFinderLoader(compact: true));
                }
                if (snapshot.hasError) {
                  return _EmptyState(
                    message: 'Не удалось загрузить участников',
                    hint: 'Попробуй ещё раз.',
                    onRetry: _reload,
                  );
                }
                final members = snapshot.data ?? const <TeamMember>[];
                if (members.isEmpty) {
                  return const Text('Других участников пока нет');
                }
                return Column(children: [
                  for (final member in members)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(member.displayName),
                      subtitle: member.contacts.isEmpty
                          ? null
                          : SelectableText(member.contacts),
                      trailing: widget.isOwner
                          ? TextButton(
                              onPressed: () => _remove(member),
                              child: const Text('Исключить'),
                            )
                          : null,
                    ),
                ]);
              },
            ),
          ],
        ),
      ),
      actions: [
        if (!widget.isOwner && widget.leaveApplicationId != null)
          TextButton(
            onPressed: _leave,
            style: TextButton.styleFrom(foregroundColor: _TF.danger),
            child: const Text('Покинуть команду'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}

class _EditProjectDialog extends StatefulWidget {
  const _EditProjectDialog({required this.project});

  final Project project;

  @override
  State<_EditProjectDialog> createState() => _EditProjectDialogState();
}

class _EditProjectDialogState extends State<_EditProjectDialog> {
  final _form = GlobalKey<FormState>();
  final _api = ProjectApi();
  late final TextEditingController _title;
  late String _type;
  late final TextEditingController _description;
  late final TextEditingController _skills;
  late final TextEditingController _location;
  late final TextEditingController _deadline;
  late final TextEditingController _maxMembers;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.project;
    _title = TextEditingController(text: p.title);
    _type = projectTypes.contains(p.type) ? p.type : projectTypes[1];
    _description = TextEditingController(text: p.description);
    _skills = TextEditingController(text: p.skills.join(', '));
    _location = TextEditingController(text: p.location);
    _deadline = TextEditingController(text: p.deadline ?? '');
    _maxMembers = TextEditingController(text: p.maxMembers.toString());
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _skills.dispose();
    _location.dispose();
    _deadline.dispose();
    _maxMembers.dispose();
    _api.dispose();
    super.dispose();
  }

  List<String> _parseSkills(String value) => value
      .split(',')
      .map((skill) => skill.trim())
      .where((skill) => skill.isNotEmpty)
      .toSet()
      .toList();

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await _api.updateProject(
        id: widget.project.id,
        title: _title.text.trim(),
        type: _type,
        description: _description.text.trim(),
        skills: _parseSkills(_skills.text),
        location: _location.text.trim(),
        deadline: _deadline.text.trim(),
        maxMembers: int.parse(_maxMembers.text.trim()),
      );
      if (mounted) Navigator.of(context).pop(updated);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is ApiException
            ? error.message
            : 'Не удалось сохранить изменения.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final minMembers =
        widget.project.currentMembers < 2 ? 2 : widget.project.currentMembers;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Редактировать проект'),
        content: Form(
          key: _form,
          child: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _title,
                  readOnly: _saving,
                  decoration: InputDecoration(
                    labelText: 'Название проекта',
                    suffix: _inputLength(_title, _projectTitleLimit),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Заполни поле'
                      : _storedTextLengthError(value, _projectTitleLimit),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Тип проекта'),
                  items: [
                    for (final type in projectTypes)
                      DropdownMenuItem(value: type, child: Text(type)),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) setState(() => _type = value);
                        },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  readOnly: _saving,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Расскажи об идее',
                    suffix:
                        _inputLength(_description, _projectDescriptionLimit),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Заполни поле'
                      : _storedTextLengthError(value, _projectDescriptionLimit),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _skills,
                  readOnly: _saving,
                  decoration: const InputDecoration(
                    labelText: 'Какие навыки нужны?',
                    hintText:
                        'До $_projectSkillLimit знаков на навык · через запятую',
                  ),
                  validator: (value) {
                    final skills = _parseSkills(value ?? '');
                    if (skills.isEmpty) return 'Заполни поле';
                    return skills
                            .any((s) => s.runes.length > _projectSkillLimit)
                        ? 'До $_projectSkillLimit символов на навык'
                        : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _location,
                  readOnly: _saving,
                  decoration: InputDecoration(
                    labelText: 'Где проходит проект?',
                    suffix: _inputLength(_location, _projectLocationLimit),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Заполни поле'
                      : _storedTextLengthError(value, _projectLocationLimit),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _deadline,
                  readOnly: _saving,
                  decoration: const InputDecoration(
                    labelText: 'Дедлайн (необязательно)',
                    hintText: 'Например, 18 мая',
                  ),
                  validator: (value) => _storedTextLengthError(value),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _maxMembers,
                  readOnly: _saving,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Количество участников',
                    helperText: 'Включая автора · минимум $minMembers',
                  ),
                  validator: (value) {
                    final count = int.tryParse(value?.trim() ?? '');
                    return count == null || count < minMembers
                        ? 'Укажи целое число от $minMembers'
                        : null;
                  },
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_error!,
                        style: const TextStyle(color: _TF.danger)),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: Text(_saving ? 'Сохраняем…' : 'Сохранить'),
          ),
        ],
      ),
    );
  }
}

Future<bool> _confirmActionDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final confirmed = await _showMembershipDialog<bool>(
    context: context,
    child: AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Отмена'),
        ),
        destructive
            ? TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: TextButton.styleFrom(foregroundColor: _TF.danger),
                child: Text(confirmLabel),
              )
            : FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(confirmLabel),
              ),
      ],
    ),
  );
  return confirmed == true;
}

class _MembershipReasonDialog extends StatefulWidget {
  const _MembershipReasonDialog({
    required this.title,
    required this.subject,
    required this.submit,
  });

  final String title;
  final String subject;
  final Future<void> Function(String) submit;

  @override
  State<_MembershipReasonDialog> createState() =>
      _MembershipReasonDialogState();
}

class _MembershipReasonDialogState extends State<_MembershipReasonDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _submitting = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.submit(_reason.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error is ApiException
            ? error.message
            : 'Не удалось выполнить действие. Попробуй ещё раз.';
      });
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Form(
          key: _form,
          child: SizedBox(
            width: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.subject),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _reason,
                  readOnly: _submitting,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Причина',
                    helperText: 'До 500 символов',
                  ),
                  validator: (value) {
                    final reason = value!.trim();
                    if (reason.isEmpty) return 'Укажи причину';
                    if (reason.runes.length > 500) return 'До 500 символов';
                    return null;
                  },
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: Text(_submitting ? 'Отправляем…' : 'Подтвердить'),
          ),
        ],
      ),
    );
  }
}
