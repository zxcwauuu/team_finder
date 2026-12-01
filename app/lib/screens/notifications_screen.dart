part of '../main.dart';

class _NotificationsScreen extends StatefulWidget {
  const _NotificationsScreen({required this.active});

  final bool active;

  @override
  State<_NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<_NotificationsScreen> {
  final _api = ProjectApi();
  Future<List<TeamNotification>>? _notifications;

  @override
  void didUpdateWidget(covariant _NotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _reload();
  }

  void _reload() {
    setState(() {
      _notifications = _api.getNotifications();
    });
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      eyebrow: 'Аккаунт / Уведомления',
      title: 'Уведомления',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            label: const Text('Обновить уведомления'),
          ),
          FutureBuilder<List<TeamNotification>>(
            future: _notifications,
            builder: (context, snapshot) {
              if (_notifications == null) return const SizedBox.shrink();
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: _TeamFinderLoader(compact: true));
              }
              if (snapshot.hasError) {
                return _EmptyState(
                  message: 'Не удалось загрузить уведомления',
                  hint: 'Попробуй ещё раз.',
                  onRetry: _reload,
                );
              }
              final notifications = snapshot.data!;
              if (notifications.isEmpty) {
                return const _EmptyState(
                  message: 'Уведомлений пока нет',
                  hint: 'Здесь появятся события по твоим заявкам и командам.',
                );
              }
              return Column(children: [
                for (final notification in notifications)
                  _NotificationCard(notification: notification),
              ]);
            },
          ),
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification});

  final TeamNotification notification;

  @override
  Widget build(BuildContext context) {
    final date = notification.createdAt.toLocal();
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: true,
    );
    final formattedDate = [
      date.day.toString().padLeft(2, '0'),
      date.month.toString().padLeft(2, '0'),
      date.year,
    ].join('.');
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notification.projectTitle,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(notification.description),
              if (notification.reason case final reason?)
                Text('Причина: $reason'),
              const SizedBox(height: 4),
              Text('$formattedDate · $time',
                  style: const TextStyle(color: _TF.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
