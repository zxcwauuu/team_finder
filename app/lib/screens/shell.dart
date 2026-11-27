part of '../main.dart';

class _MainShell extends StatefulWidget {
  const _MainShell({required this.onLoggedOut, super.key});

  final VoidCallback onLoggedOut;

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  var selectedIndex = 0;
  final feedKey = GlobalKey<_FeedScreenState>();

  @override
  Widget build(BuildContext context) {
    final pages = [
      FeedScreen(key: feedKey, showNavigation: false),
      const _RequestsScreen(),
      _CreateProjectScreen(onCreated: () => feedKey.currentState?.reload()),
      _ProfileScreen(onLoggedOut: widget.onLoggedOut),
    ];
    return Scaffold(
      body: _AnimatedPageStack(index: selectedIndex, children: pages),
      bottomNavigationBar: _BottomNavigation(
        selectedIndex: selectedIndex,
        onSelected: (index) => setState(() => selectedIndex = index),
      ),
    );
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
