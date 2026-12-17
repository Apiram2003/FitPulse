import 'package:fitpulse/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tapLabel(WidgetTester t, String label) async {
  final target = find.text(label).last;
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('Five tabs, scroll retention and back at $scale', (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(const FitPulseApp());
      await tapLabel(t, 'Continue as Guest');
      final nav = find.byType(NavigationBar);
      const labels = ['Home', 'Workout', 'Nutrition', 'Health', 'More'];
      for (final (i, label) in labels.indexed) {
        if (i > 0) await tapLabel(t, label);
        expect(t.widget<NavigationBar>(nav).selectedIndex, i);
        final selected = find.descendant(
          of: nav,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.selected == true,
          ),
        );
        expect(
          find.descendant(of: selected, matching: find.text(label)),
          findsOneWidget,
        );
        expect(
          t.getSize(find.byType(NavigationDestination).at(i)).shortestSide,
          greaterThanOrEqualTo(48),
        );
        expect(
          find.text(
            [
              'Dashboard',
              'Workout plans',
              'Meal records',
              'Health records',
              'Profile',
            ][i],
          ),
          findsOneWidget,
        );
      }
      await t.ensureVisible(find.text('Exit Guest Mode'));
      await t.pumpAndSettle();
      final offset = t.getTopLeft(find.text('Exit Guest Mode'));
      await tapLabel(t, 'Workout');
      await tapLabel(t, 'More');
      expect(t.getTopLeft(find.text('Exit Guest Mode')), offset);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.widget<NavigationBar>(nav).selectedIndex, 0);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Continue as Guest'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('Exit removes guest history and access', (t) async {
    await t.pumpWidget(const FitPulseApp());
    for (final label in ['Continue as Guest', 'More', 'Exit Guest Mode']) {
      await tapLabel(t, label);
    }
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);
    expect(find.byType(NavigationBar), findsNothing);
    nav.pushNamed('/main');
    await t.pumpAndSettle();
    expect(find.text('Access restricted'), findsOneWidget);
  });
}
