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
    required this.project,
    required this.onMembershipChanged,
  });

  final Project project;
  final VoidCallback onMembershipChanged;

  @override
  State<_TeamMembersDialog> createState() => _TeamMembersDialogState();
}

class _TeamMembersDialogState extends State<_TeamMembersDialog> {
  final _api = ProjectApi();
  late Future<List<TeamMember>> _members;

  @override
  void initState() {
    super.initState();
    _members = _api.getTeamMembers(widget.project.id);
  }

  void _reload() {
    setState(() {
      _members = _api.getTeamMembers(widget.project.id);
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
    widget.onMembershipChanged();
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Участники проекта'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.project.title),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(AuthService.instance.session?.user.displayName ??
                  widget.project.author),
              subtitle: const Text('Владелец проекта'),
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
                      trailing: TextButton(
                        onPressed: () => _remove(member),
                        child: const Text('Исключить'),
                      ),
                    ),
                ]);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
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
