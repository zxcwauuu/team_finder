part of '../main.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({
    required this.showNavigation,
    this.active = true,
    super.key,
  });

  final bool showNavigation;
  final bool active;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _api = ProjectApi();
  Future<List<Project>>? projectsFuture;
  final searchController = TextEditingController();
  var searchQuery = '';
  var selectedFilter = 0;

  @override
  void didUpdateWidget(covariant FeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) reload();
  }

  @override
  void dispose() {
    searchController.dispose();
    _api.dispose();
    super.dispose();
  }

  void reload() {
    if (mounted) {
      setState(() {
        projectsFuture = null;
      });
    }
  }

  Future<void> _refresh() async {
    final next = _api.getProjects();
    setState(() {
      projectsFuture = next;
    });
    try {
      await next;
    } catch (_) {
      // Error state is rendered by FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<List<Project>>(
          future: projectsFuture ??= _api.getProjects(),
          builder: (context, snapshot) {
            final projects = snapshot.data ?? const <Project>[];
            final visibleProjects = projects.where((project) {
              final query = searchQuery.trim().toLowerCase();
              final matchesSearch = query.isEmpty ||
                  project.title.toLowerCase().contains(query) ||
                  project.description.toLowerCase().contains(query) ||
                  project.skills
                      .any((skill) => skill.toLowerCase().contains(query));
              final matchesFilter = switch (selectedFilter) {
                0 => true,
                1 => project.type.startsWith('Хакатон'),
                2 => project.type.startsWith('Pet-проект'),
                3 => project.type.startsWith('Учебный'),
                4 => project.type.startsWith('Коммерческий'),
                _ => true,
              };
              return matchesSearch && matchesFilter;
            }).toList();
            return RefreshIndicator(
              onRefresh: _refresh,
              color: _TF.lime,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
                children: [
                  const _BrandWordmark(),
                  const SizedBox(height: 28),
                  _Header(),
                  const SizedBox(height: 22),
                  _SearchField(
                    controller: searchController,
                    hasQuery: searchQuery.isNotEmpty,
                    onChanged: (value) => setState(() => searchQuery = value),
                    onClear: () {
                      searchController.clear();
                      setState(() => searchQuery = '');
                    },
                  ),
                  const SizedBox(height: 14),
                  _FilterChips(
                    selected: selectedFilter,
                    onSelected: (value) =>
                        setState(() => selectedFilter = value),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                          child: Text('Проекты рядом',
                              style:
                                  Theme.of(context).textTheme.headlineSmall)),
                      IconButton(
                        tooltip: 'Обновить ленту',
                        onPressed: reload,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(child: _TeamFinderLoader(compact: true)),
                    )
                  else if (visibleProjects.isEmpty)
                    _EmptyState(
                        message: snapshot.hasError
                            ? 'Не удалось загрузить проекты'
                            : 'Проекты не найдены',
                        hint: snapshot.hasError
                            ? 'Проверь соединение и попробуй ещё раз.'
                            : 'Измени запрос или выбери другой фильтр.',
                        onRetry: snapshot.hasError ? reload : null)
                  else
                    LayoutBuilder(builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 900 ? 2 : 1;
                      final width =
                          (constraints.maxWidth - (columns - 1) * 16) / columns;
                      return Wrap(spacing: 16, runSpacing: 16, children: [
                        for (final project in visibleProjects)
                          SizedBox(
                              width: width,
                              child: _ProjectCard(
                                project: project,
                                onChanged: reload,
                              )),
                      ]);
                    }),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: widget.showNavigation
          ? _BottomNavigation(
              selectedIndex: 0,
              onSelected: (_) {},
            )
          : null,
    );
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.session?.user;
    final name = user?.displayName;
    final initials = name
            ?.trim()
            .split(RegExp(r'\s+'))
            .where((part) => part.isNotEmpty)
            .map((part) => part[0])
            .take(2)
            .join() ??
        '';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name == null ? 'Проекты' : 'Проекты / $name',
                style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 4),
            Text('Найди свою\nкоманду',
                style: Theme.of(context).textTheme.displaySmall),
          ],
        )),
        const SizedBox(width: 16),
        CircleAvatar(
          radius: 21,
          backgroundColor: _TF.elevated,
          foregroundColor: _TF.text,
          child: initials.isEmpty
              ? const Icon(Icons.person_outline)
              : Text(initials,
                  style: const TextStyle(fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hasQuery,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Найти проект или навык',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: hasQuery
            ? IconButton(
                tooltip: 'Очистить поиск',
                onPressed: onClear,
                icon: const Icon(Icons.close),
              )
            : null,
        filled: true,
        fillColor: _TF.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _TF.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _TF.line),
        ),
      ),
    );
  }
}

class _FilterChips extends StatefulWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  State<_FilterChips> createState() => _FilterChipsState();
}

class _FilterChipsState extends State<_FilterChips> {
  final labels = const [
    'Все проекты',
    'Хакатоны',
    'Pet-проекты',
    'Учебные',
    'Коммерческие',
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (var index = 0; index < labels.length; index++)
        ChoiceChip(
          label: Text(labels[index]),
          visualDensity: VisualDensity.compact,
          selected: widget.selected == index,
          onSelected: (_) => widget.onSelected(index),
          selectedColor: _TF.elevated,
          backgroundColor: _TF.surface,
          side:
              BorderSide(color: widget.selected == index ? _TF.lime : _TF.line),
          showCheckmark: false,
        ),
    ]);
  }
}
