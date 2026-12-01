part of '../main.dart';

class ProjectDetailsScreen extends StatelessWidget {
  const ProjectDetailsScreen({required this.project, super.key});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final isOwner = project.ownerId != null &&
        project.ownerId == AuthService.instance.session?.user.id;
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
                        Text(project.type,
                            style: const TextStyle(
                                color: Color(0xFFC8F169),
                                fontSize: 13,
                                fontWeight: FontWeight.w500)),
                        const SizedBox(height: 7),
                        Text(project.title,
                            style: const TextStyle(
                                color: _TF.text,
                                fontSize: 36,
                                fontWeight: FontWeight.w500,
                                height: 1.08)),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('⌖ ${project.location.split(' · ').first}',
                                style: const TextStyle(
                                    color: Color(0xFFBBBBBB), fontSize: 12)),
                            Text(
                                project.location.contains('до')
                                    ? project.location.split(' · ').last
                                    : 'Без дедлайна',
                                style: const TextStyle(
                                    color: Color(0xFFBBBBBB), fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const _DetailSectionTitle(title: 'О проекте'),
                  Text(project.description,
                      style: const TextStyle(color: _TF.muted, height: 1.45)),
                  const Divider(height: 36),
                  const _DetailSectionTitle(title: 'Нам нужны'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: project.skills
                        .map((skill) => Chip(
                            label: Text(skill),
                            labelStyle: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w500),
                            backgroundColor: _TF.elevated,
                            side: BorderSide.none))
                        .toList(),
                  ),
                  const SizedBox(height: 18),
                  _DetailRow(label: 'Команда', value: project.members),
                  const Divider(height: 36),
                  const _DetailSectionTitle(title: 'Команда'),
                  Row(
                    children: [
                      CircleAvatar(
                          backgroundColor: _TF.elevated,
                          foregroundColor: _TF.text,
                          child: Text(project.author
                              .trim()
                              .split(RegExp(r'\s+'))
                              .where((part) => part.isNotEmpty)
                              .map((part) => part[0])
                              .take(2)
                              .join())),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Автор проекта: ${project.author}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500))),
                    ],
                  ),
                  const SizedBox(height: 28),
                  if (project.ownerId == null)
                    const Text('У проекта нет владельца. Заявки недоступны',
                        style: TextStyle(color: _TF.muted))
                  else if (project.isFull)
                    const Text('Команда набрана',
                        style: TextStyle(color: _TF.muted))
                  else if (isOwner)
                    const Text('Это твой проект',
                        style: TextStyle(color: _TF.muted))
                  else
                    FilledButton(
                      onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          showDragHandle: true,
                          isScrollControlled: true,
                          constraints: BoxConstraints(
                              maxHeight:
                                  MediaQuery.sizeOf(context).height * 0.9),
                          builder: (_) =>
                              _ApplicationSheet(projectId: project.id)),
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
  late final TextEditingController aboutController;
  late final TextEditingController skillsController;
  late final TextEditingController contactsController;
  var submitting = false;

  @override
  void initState() {
    super.initState();
    aboutController = TextEditingController();
    skillsController = TextEditingController();
    contactsController = TextEditingController();
  }

  @override
  void dispose() {
    aboutController.dispose();
    skillsController.dispose();
    contactsController.dispose();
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
                    labelText: 'Коротко о себе',
                    helperText: _storedTextHint,
                    filled: true),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Расскажи немного о себе'
                    : _storedTextLengthError(value)),
            const SizedBox(height: 12),
            TextFormField(
                controller: skillsController,
                decoration: const InputDecoration(
                    labelText: 'Твои навыки',
                    helperText: _storedTextHint,
                    filled: true),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Укажи хотя бы один навык'
                    : _storedTextLengthError(value)),
            const SizedBox(height: 12),
            TextFormField(
                controller: contactsController,
                decoration: const InputDecoration(
                    labelText: 'Для связи',
                    hintText: 'Telegram, email или телефон',
                    helperText:
                        '$_storedTextHint\nКонтакты увидит владелец проекта',
                    helperMaxLines: 2,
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
                      var created = false;
                      String? errorMessage;
                      try {
                        created = await ProjectApi().createApplication(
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
                      if (!created) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(errorMessage ??
                                'Не удалось отправить заявку')));
                        return;
                      }
                      Navigator.of(context).pop();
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
