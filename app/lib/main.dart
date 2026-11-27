// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'models/project.dart';
import 'models/application.dart';
import 'services/project_api.dart';
import 'services/auth_service.dart';

part 'screens/shell.dart';
part 'screens/secondary_screens.dart';
part 'screens/project_details_screen.dart';
part 'screens/auth_screen.dart';

void main() {
  runApp(const TeamFinderApp());
}

class _TeamFinderPageTransitionsBuilder extends PageTransitionsBuilder {
  const _TeamFinderPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.04, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class TeamFinderApp extends StatefulWidget {
  const TeamFinderApp({super.key, this.skipAuth = false});

  final bool skipAuth;

  @override
  State<TeamFinderApp> createState() => _TeamFinderAppState();
}

class _TeamFinderAppState extends State<TeamFinderApp> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TeamFinder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC8F169),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F5F2),
        fontFamily: 'Inter',
        useMaterial3: true,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: _TeamFinderPageTransitionsBuilder(),
            TargetPlatform.iOS: _TeamFinderPageTransitionsBuilder(),
            TargetPlatform.linux: _TeamFinderPageTransitionsBuilder(),
            TargetPlatform.macOS: _TeamFinderPageTransitionsBuilder(),
            TargetPlatform.windows: _TeamFinderPageTransitionsBuilder(),
          },
        ),
      ),
      home:
          widget.skipAuth ? _MainShell(onLoggedOut: () {}) : const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late final Future<void> sessionFuture;

  @override
  void initState() {
    super.initState();
    sessionFuture = AuthService.instance.restoreSession().then((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AuthService.instance,
      builder: (context, _) => FutureBuilder<void>(
        future: sessionFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _TeamFinderLoadingScreen();
          }
          final child = AuthService.instance.session == null
              ? _AuthScreen(
                  key: const ValueKey('auth'),
                  onAuthenticated: () => setState(() {}),
                )
              : _MainShell(
                  key: const ValueKey('main-shell'),
                  onLoggedOut: () => setState(() {}),
                );
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.025),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: child,
          );
        },
      ),
    );
  }
}

class FeedScreen extends StatefulWidget {
  const FeedScreen({required this.showNavigation, super.key});

  final bool showNavigation;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  late Future<List<Project>> projectsFuture;
  var searchQuery = '';
  var selectedFilter = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    projectsFuture = ProjectApi().getProjects();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<List<Project>>(
          future: projectsFuture,
          builder: (context, snapshot) {
            final projects = snapshot.hasError
                ? const <Project>[]
                : snapshot.data ?? Project.demoProjects;
            final visibleProjects = projects.where((project) {
              final query = searchQuery.trim().toLowerCase();
              final matchesSearch = query.isEmpty ||
                  project.title.toLowerCase().contains(query) ||
                  project.description.toLowerCase().contains(query) ||
                  project.skills
                      .any((skill) => skill.toLowerCase().contains(query));
              final matchesFilter = selectedFilter == 0 ||
                  (selectedFilter == 1 && project.type.startsWith('Хакатон')) ||
                  (selectedFilter == 2 &&
                      project.type.startsWith('Pet-проект'));
              return matchesSearch && matchesFilter;
            }).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 100),
              children: [
                _Header(),
                const SizedBox(height: 22),
                _SearchField(
                    onChanged: (value) => setState(() => searchQuery = value)),
                const SizedBox(height: 14),
                _FilterChips(
                  selected: selectedFilter,
                  onSelected: (value) => setState(() => selectedFilter = value),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Проекты рядом',
                        style: Theme.of(context).textTheme.headlineSmall),
                    TextButton(onPressed: () {}, child: const Text('Все')),
                  ],
                ),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: _TeamFinderLoader(compact: true)),
                  ),
                if (visibleProjects.isEmpty)
                  _EmptyState(
                      message: snapshot.hasError
                          ? 'Не удалось загрузить проекты'
                          : 'Проекты не найдены',
                      hint: snapshot.hasError
                          ? 'Проверь соединение и попробуй ещё раз.'
                          : 'Измени запрос или выбери другой фильтр.',
                      onRetry: snapshot.hasError ? reload : null)
                else
                  ...visibleProjects.map((project) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _ProjectCard(project: project),
                      )),
              ],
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
    final name = user?.displayName ?? 'Анна';
    final initials =
        name.trim().split(RegExp(r'\s+')).map((part) => part[0]).take(2).join();
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ДОБРОЕ УТРО, ${name.toUpperCase()}',
                style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 4),
            Text('Найди свою\nкоманду',
                style: Theme.of(context).textTheme.displaySmall),
          ],
        ),
        CircleAvatar(
          radius: 21,
          backgroundColor: Color(0xFFC8F169),
          child: Text(initials, style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Найти проект или навык',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: const Icon(Icons.tune),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E5E1)),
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
  final labels = ['Все проекты', 'Хакатоны', 'Pet-проекты'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < labels.length; index++) ...[
            ChoiceChip(
              label: Text(labels[index]),
              selected: widget.selected == index,
              onSelected: (_) => widget.onSelected(index),
              selectedColor: const Color(0xFFC8F169),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE5E5E1)),
            ),
            if (index < labels.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: const BorderSide(color: Color(0xFFE5E5E1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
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
                          style: const TextStyle(
                              color: Color(0xFF737373), fontSize: 12)),
                    ],
                  ),
                ),
                const _StatusBadge(),
              ],
            ),
            const SizedBox(height: 12),
            Text(project.description,
                style: const TextStyle(color: Color(0xFF737373), fontSize: 13)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: project.skills
                  .map((skill) => Chip(
                        label: Text(skill),
                        labelStyle: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700),
                        backgroundColor: Color(0xFFEFF9D8),
                        side: BorderSide.none,
                        padding: EdgeInsets.zero,
                      ))
                  .toList(),
            ),
            const Divider(height: 25),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                    child: Text(project.location,
                        style: const TextStyle(
                            color: Color(0xFF737373), fontSize: 11))),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    PageRouteBuilder<void>(
                      pageBuilder: (_, animation, __) =>
                          ProjectDetailsScreen(project: project),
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
  const _StatusBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
          color: const Color(0xFFC8F169),
          borderRadius: BorderRadius.circular(8)),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text('Открыт',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation(
      {required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Лента'),
        NavigationDestination(
            icon: Icon(Icons.favorite_border), label: 'Заявки'),
        NavigationDestination(icon: Icon(Icons.add), label: 'Создать'),
        NavigationDestination(
            icon: Icon(Icons.person_outline), label: 'Профиль'),
      ],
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
                            .withOpacity(0.18 + progress * 0.2),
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
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Подожди немного',
                style: TextStyle(color: Color(0xFF737373), fontSize: 12),
              ),
            ],
          ],
        );
      },
    );
  }
}
