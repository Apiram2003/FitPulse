import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitpulse/app.dart';

void main() {
  testWidgets('FitPulse starts with the application title', (tester) async {
    await tester.pumpWidget(const FitPulseApp());

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'FitPulse');
    expect(find.text('FitPulse'), findsOneWidget);
  });

  testWidgets('Welcome opens guest Home', (tester) async {
    await tester.pumpWidget(const FitPulseApp());
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.text('Continue as Guest'));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });
}
