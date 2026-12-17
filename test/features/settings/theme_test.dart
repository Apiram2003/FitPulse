import 'dart:async';

import 'package:fitpulse/app.dart';
import 'package:fitpulse/features/settings/repositories/theme_preferences_repository.dart';
import 'package:fitpulse/features/settings/viewmodels/theme_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStorage {
  String? value;
  bool fail = false;
  final writes = <String>[];
  Completer<void>? gate;
}

class FakePreferences extends Fake implements SharedPreferencesAsync {
  FakePreferences(this.store);
  final MemoryStorage store;
  @override
  Future<String?> getString(String key) async {
    expect(key, 'fitpulse.theme_mode');
    if (store.fail) throw Exception();
    return store.value;
  }

  @override
  Future<void> setString(String key, String value) async {
    expect(key, 'fitpulse.theme_mode');
    if (store.fail) throw Exception();
    store.writes.add(value);
    if (value == 'dark') await store.gate?.future;
    store.value = value;
  }
}

void main() {
  late MemoryStorage store;
  late ThemePreferencesRepository repo;
  late ThemeViewModel vm;
  setUp(() {
    store = MemoryStorage();
    repo = ThemePreferencesRepository(FakePreferences(store));
    vm = ThemeViewModel(repo);
  });
  for (final value in [null, 'light', 'dark', 'invalid']) {
    test('Read preference $value', () async {
      store.value = value;
      expect(
        await repo.load(),
        value == 'dark' ? ThemeMode.dark : ThemeMode.light,
      );
    });
  }
  test('Only explicit modes persist', () async {
    expect(await repo.save(ThemeMode.dark), isTrue);
    expect(store.value, 'dark');
    expect(await repo.save(ThemeMode.system), isFalse);
    expect(store.value, 'dark');
  });
  test('Storage failures preserve session selection', () async {
    store.fail = true;
    await vm.load();
    expect(vm.mode, ThemeMode.light);
    expect(await vm.select(ThemeMode.dark), isFalse);
    expect(vm.mode, ThemeMode.dark);
    store.fail = false;
    expect(await vm.select(ThemeMode.light), isTrue);
  });
  test('Only changes notify and persist', () async {
    var count = 0;
    vm.addListener(() => count++);
    expect(vm.mode, ThemeMode.light);
    await vm.select(ThemeMode.dark);
    await vm.select(ThemeMode.dark);
    await vm.select(ThemeMode.light);
    expect(count, 2);
    expect(store.writes, ['dark', 'light']);
  });
  test('Delayed write cannot overwrite the latest choice', () async {
    store.gate = Completer();
    final first = vm.select(ThemeMode.dark);
    final last = vm.select(ThemeMode.light);
    expect(vm.mode, ThemeMode.light);
    await Future<void>.delayed(Duration.zero);
    expect(store.writes, ['dark']);
    store.gate!.complete();
    await Future.wait([first, last]);
    expect(store.value, 'light');
  });
  for (final scale in [1.0, 2.0]) {
    testWidgets('Appearance selection, restoration and back at $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        FitPulseApp(initializedTheme: ThemeViewModel(repo)),
      );
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      void check(String label, Brightness brightness) {
        final tile = find.widgetWithText(ListTile, label);
        expect(tester.widget<ListTile>(tile).selected, isTrue);
        expect(Theme.of(tester.element(tile)).brightness, brightness);
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
      }

      await tester.ensureVisible(find.text('Continue as Guest'));
      await tap(find.text('Continue as Guest'));
      await tap(find.text('More'));
      await tester.ensureVisible(find.text('Appearance'));
      await tap(find.text('Appearance'));
      check('Light Mode', Brightness.light);
      await tap(find.text('Dark Mode'));
      check('Dark Mode', Brightness.dark);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        4,
      );
      await tester.pumpWidget(const SizedBox());
      expect(store.value, "dark");
      final restored = ThemeViewModel(repo);
      await restored.load();
      await tester.pumpWidget(FitPulseApp(initializedTheme: restored));
      expect(
        Theme.of(tester.element(find.text('FitPulse'))).brightness,
        Brightness.dark,
      );
      await tap(find.byTooltip('Appearance'));
      await tap(find.text('Light Mode'));
      check('Light Mode', Brightness.light);
      expect(store.value, 'light');
      expect(tester.takeException(), isNull);
    });
  }
}
