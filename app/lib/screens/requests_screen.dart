part of '../main.dart';

class _RequestsScreen extends StatefulWidget {
  const _RequestsScreen({required this.active, required this.onStatusChanged});

  final bool active;
  final VoidCallback onStatusChanged;

  @override
  State<_RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<_RequestsScreen> {
  final _api = ProjectApi();
  Future<List<Application>>? applicationsFuture;

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      applicationsFuture = _api.getApplications();
    }
  }

  @override
  void didUpdateWidget(covariant _RequestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) reload();
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  void reload() {
    setState(() {
      applicationsFuture = _api.getApplications();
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
          if (applicationsFuture == null) return const SizedBox.shrink();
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
                          api: _api,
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
