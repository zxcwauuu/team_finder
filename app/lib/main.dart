// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'models/project.dart';
import 'models/application.dart';
import 'models/team_member.dart';
import 'models/team_notification.dart';
import 'services/project_api.dart';
import 'services/auth_service.dart';

part 'theme.dart';
part 'screens/widgets.dart';
part 'screens/shell.dart';
part 'screens/feed_screen.dart';
part 'screens/requests_screen.dart';
part 'screens/create_project_screen.dart';
part 'screens/profile_screen.dart';
part 'screens/team_screens.dart';
part 'screens/notifications_screen.dart';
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
    if (MediaQuery.disableAnimationsOf(context)) return child;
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
      theme: _TF.theme,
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
