part of '../main.dart';

const _storedTextLimit = 255;
const _projectDescriptionLimit = 2000;
const _projectTitleLimit = 80;
const _projectLocationLimit = 100;
const _projectSkillLimit = 50;
const _applicationSkillsLimit = 150;
const _profileSkillsLimit = 20;

String _clipRunes(String value, int limit) {
  final runes = value.runes;
  if (runes.length <= limit) return value;
  return String.fromCharCodes(runes.take(limit));
}

String? _storedTextLengthError(String? value, [int limit = _storedTextLimit]) =>
    (value?.runes.length ?? 0) > limit ? 'До $limit символов' : null;

Widget _inputLength(TextEditingController controller, int limit) {
  return ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final length = value.text.runes.length;
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Text(
          '$length/$limit',
          semanticsLabel: '$length из $limit символов',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: length > limit
                    ? Theme.of(context).colorScheme.error
                    : _TF.muted,
              ),
        ),
      );
    },
  );
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, this.onChanged});

  final Project project;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final statusLabel = project.displayStatus;
    return Card(
      elevation: 0,
      color: _TF.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _TF.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(project.type,
                          style: Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: 4),
                      Text(project.title,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 3),
                      Text('Автор: ${project.author} · ${project.members}',
                          style:
                              const TextStyle(color: _TF.muted, fontSize: 13)),
                    ],
                  ),
                ),
                _StatusBadge(
                  label: statusLabel,
                  active: statusLabel == 'Открыт',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(project.description,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _TF.text, fontSize: 16)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: project.skills
                  .map((skill) => Chip(
                        label: Text(skill),
                        labelStyle: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500),
                        backgroundColor: _TF.elevated,
                        side: BorderSide.none,
                        padding: EdgeInsets.zero,
                      ))
                  .toList(),
            ),
            const Divider(height: 25),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 12,
              children: [
                Text(project.locationSummary,
                    style: const TextStyle(color: _TF.muted, fontSize: 13)),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    PageRouteBuilder<void>(
                      pageBuilder: (_, animation, __) => ProjectDetailsScreen(
                        project: project,
                        onProjectChanged: onChanged,
                      ),
                      transitionDuration: const Duration(milliseconds: 420),
                      reverseTransitionDuration:
                          const Duration(milliseconds: 300),
                      transitionsBuilder: (_, animation, __, child) {
                        final curved = CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        );
                        return FadeTransition(
                          opacity: curved,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.06, 0),
                              end: Offset.zero,
                            ).animate(curved),
                            child: child,
                          ),
                        );
                      },
                    ),
                  ),
                  child: const Text('Подробнее'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, this.active = true});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
          color: _TF.surface, borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text('• $label',
            style: TextStyle(
                color: active ? _TF.lime : _TF.muted,
                fontSize: 13,
                fontWeight: FontWeight.w500)),
      ),
    );
  }
}

class _NotificationsIcon extends StatelessWidget {
  const _NotificationsIcon({required this.unreadCount});

  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    const icon = Icon(Icons.notifications_none);
    if (unreadCount <= 0) return icon;
    return Badge.count(
      count: unreadCount,
      backgroundColor: _TF.lime,
      textColor: _TF.background,
      child: icon,
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({
    required this.selectedIndex,
    required this.onSelected,
    this.unreadCount = 0,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      destinations: [
        const NavigationDestination(
            icon: Icon(Icons.home_outlined), label: 'Лента'),
        const NavigationDestination(
            icon: Icon(Icons.favorite_border), label: 'Заявки'),
        const NavigationDestination(icon: Icon(Icons.add), label: 'Создать'),
        const NavigationDestination(
            icon: Icon(Icons.person_outline), label: 'Профиль'),
        NavigationDestination(
            icon: _NotificationsIcon(unreadCount: unreadCount),
            label: 'Уведомления'),
      ],
    );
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
    this.api,
    this.onStatusChanged,
    this.canManage = true,
    this.onLeave,
    this.onWithdraw,
    this.onViewTeam,
  });

  final Application application;
  final ProjectApi? api;
  final VoidCallback? onStatusChanged;
  final bool canManage;
  final VoidCallback? onLeave;
  final VoidCallback? onWithdraw;
  final VoidCallback? onViewTeam;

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
        if (!canManage &&
            application.status == 'ACCEPTED' &&
            application.ownerContacts != null &&
            application.ownerContacts!.isNotEmpty) ...[
          const SizedBox(height: 4),
          SelectableText(
            'Контакты владельца: ${application.ownerContacts}',
            style: const TextStyle(color: _TF.lime),
          ),
        ],
        Row(children: [
          Expanded(child: Text(application.statusLabel)),
          if (canManage && application.status == 'PENDING')
            PopupMenuButton<String>(
              onSelected: (status) async {
                var updated = false;
                String? errorMessage;
                final localApi = api == null ? ProjectApi() : null;
                try {
                  updated = await (api ?? localApi!).updateApplicationStatus(
                      id: application.id, status: status);
                } on TimeoutException {
                  errorMessage = 'Сервер не ответил вовремя. Попробуй ещё раз.';
                } on ApiException catch (error) {
                  errorMessage = error.message;
                } finally {
                  localApi?.dispose();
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
        if (onWithdraw != null || onViewTeam != null || onLeave != null)
          Wrap(
            spacing: 4,
            children: [
              if (onWithdraw != null)
                TextButton(
                  onPressed: onWithdraw,
                  child: const Text('Отозвать заявку'),
                ),
              if (onViewTeam != null)
                TextButton.icon(
                  onPressed: onViewTeam,
                  icon: const Icon(Icons.group_outlined),
                  label: const Text('Команда'),
                ),
              if (onLeave != null)
                TextButton(
                  onPressed: onLeave,
                  child: const Text('Покинуть команду'),
                ),
            ],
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

class _TeamFinderLoadingScreen extends StatelessWidget {
  const _TeamFinderLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: _TeamFinderLoader()),
    );
  }
}

class _TeamFinderLoader extends StatefulWidget {
  const _TeamFinderLoader({this.compact = false});

  final bool compact;

  @override
  State<_TeamFinderLoader> createState() => _TeamFinderLoaderState();
}

class _TeamFinderLoaderState extends State<_TeamFinderLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..repeat();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.compact ? 28.0 : 74.0;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final progress = Curves.easeInOut.transform(controller.value);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.scale(
                    scale: 0.72 + progress * 0.28,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFC8F169)
                            .withValues(alpha: 0.18 + progress * 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(width: size, height: size),
                    ),
                  ),
                  Transform.rotate(
                    angle: controller.value * 2 * 3.1415926535,
                    child: Container(
                      width: size * 0.45,
                      height: size * 0.45,
                      decoration: const BoxDecoration(
                        color: Color(0xFFC8F169),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!widget.compact) ...[
              const SizedBox(height: 18),
              const Text(
                'Собираем твою команду',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 6),
              const Text(
                'Подожди немного',
                style: TextStyle(color: _TF.muted, fontSize: 13),
              ),
            ],
          ],
        );
      },
    );
  }
}
