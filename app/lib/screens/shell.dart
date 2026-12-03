part of '../main.dart';

class _MainShell extends StatefulWidget {
  const _MainShell({required this.onLoggedOut, super.key});

  final VoidCallback onLoggedOut;

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  var selectedIndex = 0;
  var unreadNotificationsCount = 0;
  final feedKey = GlobalKey<_FeedScreenState>();
  final _unreadApi = ProjectApi();

  @override
  void initState() {
    super.initState();
    _refreshUnreadCount();
  }

  @override
  void dispose() {
    _unreadApi.dispose();
    super.dispose();
  }

  Future<void> _refreshUnreadCount() async {
    try {
      final count = await _unreadApi.getUnreadNotificationsCount();
      if (mounted) {
        setState(() => unreadNotificationsCount = count);
      }
    } catch (_) {
      // Ignore transient failures for badge polling.
    }
  }

  void _selectTab(int index) {
    setState(() => selectedIndex = index);
    if (index != 4) _refreshUnreadCount();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      FeedScreen(
        key: feedKey,
        showNavigation: false,
        active: selectedIndex == 0,
      ),
      _RequestsScreen(
        active: selectedIndex == 1,
        onStatusChanged: () => feedKey.currentState?.reload(),
      ),
      _CreateProjectScreen(onCreated: () => feedKey.currentState?.reload()),
      _ProfileScreen(
        onLoggedOut: widget.onLoggedOut,
        active: selectedIndex == 3,
        onMembershipChanged: () => feedKey.currentState?.reload(),
      ),
      _NotificationsScreen(
        active: selectedIndex == 4,
        onRead: () {
          if (mounted && unreadNotificationsCount != 0) {
            setState(() => unreadNotificationsCount = 0);
          }
        },
      ),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 1000;
      final content = Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: _AnimatedPageStack(index: selectedIndex, children: pages),
      ));
      return Scaffold(
        body: Row(children: [
          if (wide)
            NavigationRail(
              extended: true,
              scrollable: true,
              minExtendedWidth: 232,
              backgroundColor: _TF.background,
              selectedIndex: selectedIndex,
              onDestinationSelected: _selectTab,
              leading: const Padding(
                  padding: EdgeInsets.fromLTRB(16, 24, 16, 48),
                  child: _BrandWordmark()),
              selectedIconTheme: const IconThemeData(color: _TF.lime),
              unselectedIconTheme: const IconThemeData(color: _TF.muted),
              indicatorColor: _TF.elevated,
              destinations: [
                const NavigationRailDestination(
                    icon: Icon(Icons.home_outlined), label: Text('Лента')),
                const NavigationRailDestination(
                    icon: Icon(Icons.favorite_border), label: Text('Заявки')),
                const NavigationRailDestination(
                    icon: Icon(Icons.add), label: Text('Создать')),
                const NavigationRailDestination(
                    icon: Icon(Icons.person_outline), label: Text('Профиль')),
                NavigationRailDestination(
                    icon: _NotificationsIcon(
                        unreadCount: unreadNotificationsCount),
                    label: const Text('Уведомления')),
              ],
            ),
          if (wide) const VerticalDivider(width: 1),
          Expanded(child: content),
        ]),
        bottomNavigationBar: wide
            ? null
            : _BottomNavigation(
                selectedIndex: selectedIndex,
                onSelected: _selectTab,
                unreadCount: unreadNotificationsCount,
              ),
      );
    });
  }
}

class _AnimatedPageStack extends StatelessWidget {
  const _AnimatedPageStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var childIndex = 0; childIndex < children.length; childIndex++)
          IgnorePointer(
            ignoring: childIndex != index,
            child: ExcludeSemantics(
              excluding: childIndex != index,
              child: AnimatedOpacity(
                opacity: childIndex == index ? 1 : 0,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                child: AnimatedSlide(
                  offset: childIndex == index
                      ? Offset.zero
                      : const Offset(0.035, 0),
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  child: children[childIndex],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
