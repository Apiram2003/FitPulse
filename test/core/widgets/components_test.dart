import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/core/widgets/app_button.dart';
import 'package:fitpulse/core/widgets/app_text_field.dart';
import 'package:fitpulse/core/widgets/app_card.dart';
import 'package:fitpulse/core/widgets/loading_state_widget.dart';
import 'package:fitpulse/core/widgets/empty_state_widget.dart';
import 'package:fitpulse/core/widgets/error_state_widget.dart';
import 'package:fitpulse/core/widgets/confirmation_dialog.dart';
import 'package:fitpulse/core/widgets/guest_access_dialog.dart';
import 'package:fitpulse/core/widgets/sync_status_indicator.dart';

Widget host(Widget child, {bool dark = false}) => MaterialApp(
  theme: dark ? AppTheme.dark : AppTheme.light,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('Field focus activates the stronger themed outline', (t) async {
    await t.pumpWidget(host(const AppTextField(label: 'Example')));
    final field = find.byType(InputDecorator);
    expect(t.widget<InputDecorator>(field).isFocused, isFalse);
    await t.tap(find.byType(TextField));
    await t.pumpAndSettle();
    final focused = t.widget<InputDecorator>(field);
    expect(focused.isFocused, isTrue);
    final theme = Theme.of(t.element(field)).inputDecorationTheme;
    expect(
      theme.focusedBorder!.borderSide.width,
      greaterThan(theme.enabledBorder!.borderSide.width),
    );
    expect(
      theme.focusedBorder!.borderSide.color,
      isNot(theme.enabledBorder!.borderSide.color),
    );
  });
  for (final variant in AppButtonVariant.values) {
    testWidgets('Enabled $variant size and action', (t) async {
      int taps = 0;
      await t.pumpWidget(
        host(
          AppButton(
            label: 'Action',
            variant: variant,
            icon: Icons.add,
            onPressed: () => taps++,
          ),
        ),
      );
      final button = find.byWidgetPredicate((w) => w is ButtonStyleButton);
      expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(48));
      expect(t.widget(button), switch (variant) {
        AppButtonVariant.text => isA<TextButton>(),
        AppButtonVariant.outlined => isA<OutlinedButton>(),
        _ => isA<FilledButton>(),
      });
      await t.tap(find.text('Action'));
      expect(taps, 1);
    });
  }
  testWidgets('Disabled and busy buttons ignore taps and retain labels', (
    t,
  ) async {
    int taps = 0;
    await t.pumpWidget(
      host(
        Column(
          children: [
            const AppButton(label: 'Off', onPressed: null),
            AppButton(label: 'Saving', loading: true, onPressed: () => taps++),
          ],
        ),
      ),
    );
    for (final label in ['Off', 'Saving', 'Saving']) {
      await t.tap(find.text(label));
    }
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(taps, 0);
  });
  testWidgets('Form validates, submits and leaves controller owned by caller', (
    t,
  ) async {
    final c = TextEditingController();
    final form = GlobalKey<FormState>();
    String? changed, submitted;
    await t.pumpWidget(
      host(
        Form(
          key: form,
          child: AppTextField(
            label: 'Name',
            controller: c,
            onChanged: (v) => changed = v,
            onSubmitted: (v) => submitted = v,
            validator: (v) => v!.isEmpty ? 'Required' : null,
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isFalse);
    await t.pump();
    expect(find.text('Required'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Example');
    await t.testTextInput.receiveAction(TextInputAction.done);
    expect(changed, 'Example');
    expect(submitted, changed);
    expect(form.currentState!.validate(), isTrue);
    await t.pumpWidget(const SizedBox());
    c.clear();
    c.dispose();
  });
  testWidgets('Password visibility toggles both ways', (t) async {
    await t.pumpWidget(
      host(const AppTextField(label: 'Password', password: true)),
    );
    for (final show in [true, false]) {
      expect(t.widget<TextField>(find.byType(TextField)).obscureText, show);
      await t.tap(find.byTooltip(show ? 'Show password' : 'Hide password'));
      await t.pump();
    }
    expect(t.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
  });
  testWidgets('Read only and disabled fields', (t) async {
    await t.pumpWidget(
      host(
        const Column(
          children: [
            AppTextField(label: 'A', readOnly: true),
            AppTextField(label: 'B', enabled: false),
          ],
        ),
      ),
    );
    final fields = t.widgetList<TextField>(find.byType(TextField));
    expect(fields.first.readOnly, isTrue);
    expect(fields.last.enabled, isFalse);
  });
  testWidgets('Only interactive card responds', (t) async {
    int taps = 0;
    await t.pumpWidget(
      host(
        Column(
          children: [
            const AppCard(child: Text('Static')),
            AppCard(
              title: 'Title',
              subtitle: 'Subtitle',
              onTap: () => taps++,
              child: const Text('Tap'),
            ),
          ],
        ),
      ),
    );
    expect(find.byType(InkWell), findsOneWidget);
    await t.tap(find.text('Static'));
    expect(taps, 0);
    await t.tap(find.text('Tap'));
    expect(taps, 1);
  });
  testWidgets('State messages and explicit actions', (t) async {
    int actions = 0;
    await t.pumpWidget(
      host(
        Column(
          children: [
            const LoadingStateWidget(message: 'Working'),
            EmptyStateWidget(
              icon: Icons.inbox,
              title: 'Empty',
              description: 'Nothing here',
              actionLabel: 'Add',
              onAction: () => actions++,
            ),
            ErrorStateWidget(
              title: 'Unavailable',
              message: 'Try later',
              onRetry: () => actions++,
            ),
          ],
        ),
      ),
    );
    for (final label in [
      'Working',
      'Empty',
      'Nothing here',
      'Unavailable',
      'Try later',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(actions, 0);
    await t.tap(find.text('Add'));
    expect(actions, 1);
    await t.tap(find.text('Retry'));
    expect(actions, 2);
  });
  for (final choice in ['Confirm', 'Cancel', 'Back', 'Barrier', 'Delete']) {
    testWidgets('Confirmation $choice', (t) async {
      bool? result;
      await t.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await ConfirmationDialog(
                title: 'Proceed?',
                message: 'Review first',
                destructive: choice == 'Delete',
                confirmLabel: choice == 'Delete' ? 'Delete' : 'Confirm',
              ).show(context),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      if (choice == 'Delete') {
        expect(find.bySemanticsLabel('Destructive action'), findsOneWidget);
      }
      if (choice == 'Back') {
        await t.binding.handlePopRoute();
      } else if (choice == 'Barrier') {
        await t.tapAt(const Offset(5, 5));
      } else {
        await t.tap(find.text(choice));
      }
      await t.pumpAndSettle();
      expect(result, choice == 'Confirm' || choice == 'Delete');
    });
  }
  for (final (label, expected) in [
    ('Create Account', GuestChoice.createAccount),
    ('Sign In', GuestChoice.signIn),
    ('Continue as Guest', GuestChoice.continueAsGuest),
  ]) {
    testWidgets('Guest $label', (t) async {
      GuestChoice? result;
      await t.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await GuestAccessDialog.show(context),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await t.pumpAndSettle();
      expect(result, expected);
    });
  }
  testWidgets('Explicit statuses and optional count', (t) async {
    for (final status in SyncStatus.values) {
      await t.pumpWidget(host(SyncStatusIndicator(status: status)));
      expect(find.bySemanticsLabel(status.label), findsOneWidget);
      expect(find.text(status.label), findsOneWidget);
      expect(find.byIcon(status.icon), findsOneWidget);
    }
    expect(find.text('Status unavailable'), findsOneWidget);
    await t.pumpWidget(
      host(
        const SyncStatusIndicator(status: SyncStatus.pending, pendingCount: 3),
      ),
    );
    expect(find.bySemanticsLabel('Pending changes (3)'), findsOneWidget);
  });
  for (final dark in [false, true]) {
    testWidgets('Compact enlarged components dark=$dark', (t) async {
      t.view.physicalSize = const Size(320, 480);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        host(
          Column(
            children: [
              AppButton(
                label: 'Save all changes now',
                icon: Icons.add,
                onPressed: () {},
                fullWidth: true,
              ),
              const AppTextField(label: 'Password', password: true),
              const AppCard(
                title: 'More information',
                child: SyncStatusIndicator(status: SyncStatus.unknown),
              ),
              const EmptyStateWidget(
                icon: Icons.inbox,
                title: 'Nothing to show',
              ),
              const ErrorStateWidget(title: 'Please try again'),
            ],
          ),
          dark: dark,
        ),
      );
      expect(
        Theme.of(t.element(find.byType(AppCard))).brightness,
        dark ? Brightness.dark : Brightness.light,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(host(const GuestAccessDialog(), dark: dark));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Continue as Guest'));
      expect(t.takeException(), isNull);
      await t.pumpWidget(
        host(
          const ConfirmationDialog(
            title: 'Remove example?',
            message: 'This cannot be undone.',
            destructive: true,
          ),
          dark: dark,
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
