// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:teamfinder/main.dart';

void main() {
  testWidgets('shows the TeamFinder feed', (tester) async {
    await tester.pumpWidget(const TeamFinderApp(skipAuth: true));
    await tester.pumpAndSettle();

    expect(find.text('Найди свою\nкоманду'), findsOneWidget);
    expect(find.text('EcoTrack — умный город'), findsOneWidget);

    final searchField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Найти проект или навык',
    );
    await tester.enterText(searchField, 'StudyBuddy');
    await tester.pump();
    expect(find.text('StudyBuddy'), findsWidgets);
    expect(find.text('EcoTrack — умный город'), findsNothing);
  });
}
