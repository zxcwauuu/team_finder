part of '../main.dart';

class _CreateProjectScreen extends StatefulWidget {
  const _CreateProjectScreen({required this.onCreated});

  final VoidCallback onCreated;

  @override
  State<_CreateProjectScreen> createState() => _CreateProjectScreenState();
}

class _CreateProjectScreenState extends State<_CreateProjectScreen> {
  final formKey = GlobalKey<FormState>();
  final _api = ProjectApi();
  final titleController = TextEditingController();
  var selectedType = projectTypes[1];
  final descriptionController = TextEditingController();
  final skillsController = TextEditingController();
  final locationController = TextEditingController(text: 'Онлайн');
  final deadlineController = TextEditingController();
  final maxMembersController = TextEditingController(text: '4');
  var submitting = false;

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    skillsController.dispose();
    locationController.dispose();
    deadlineController.dispose();
    maxMembersController.dispose();
    _api.dispose();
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
            DropdownButtonFormField<String>(
              initialValue: selectedType,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Тип проекта',
                filled: true,
              ),
              items: [
                for (final type in projectTypes)
                  DropdownMenuItem(value: type, child: Text(type)),
              ],
              onChanged: submitting
                  ? null
                  : (value) {
                      if (value != null) setState(() => selectedType = value);
                    },
            ),
            const SizedBox(height: 12),
            _requiredField(descriptionController, 'Расскажи об идее',
                maxLines: 4, limit: _projectDescriptionLimit),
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
              controller: deadlineController,
              decoration: const InputDecoration(
                labelText: 'Дедлайн (необязательно)',
                hintText: 'Например, 18 мая',
                filled: true,
              ),
              validator: (value) => _storedTextLengthError(value),
            ),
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
            suffix: _inputLength(controller, limit),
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
      project = await _api.createProject(
        title: titleController.text.trim(),
        type: selectedType,
        description: descriptionController.text.trim(),
        skills: _parseSkills(skillsController.text),
        location: locationController.text.trim(),
        deadline: deadlineController.text.trim(),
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
      titleController.clear();
      descriptionController.clear();
      skillsController.clear();
      deadlineController.clear();
      locationController.text = 'Онлайн';
      maxMembersController.text = '4';
      setState(() => selectedType = projectTypes[1]);
      widget.onCreated();
    }
  }
}
