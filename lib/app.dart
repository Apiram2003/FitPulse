import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_dimensions.dart';
import 'core/theme/app_theme.dart';
import 'debug/component_preview.dart';
import 'features/settings/repositories/theme_preferences_repository.dart';
import 'features/settings/viewmodels/theme_viewmodel.dart';
import 'features/settings/views/appearance_screen.dart';

class FitPulseApp extends StatelessWidget {
  const FitPulseApp({super.key, this.initializedTheme});
  final ThemeViewModel? initializedTheme;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          initializedTheme ?? ThemeViewModel(ThemePreferencesRepository()),
      child: Consumer<ThemeViewModel>(
        builder: (_, vm, child) => MaterialApp(
          title: 'FitPulse',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: vm.mode,
          themeAnimationDuration: Duration.zero,
          home: child,
        ),
        child: const _CounterPage(title: 'FitPulse'),
      ),
    );
  }
}

// Keep the starter counter until the first application screen is ready.
class _CounterPage extends StatefulWidget {
  const _CounterPage({required this.title});

  final String title;

  @override
  State<_CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<_CounterPage> {
  int _counter = 0;

  void _incrementCounter() {
    setState(() {
      _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).appBarTheme.systemOverlayStyle!,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.screenPadding,
                    vertical: AppDimensions.space8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(widget.title, style: text.headlineMedium),
                      ),

                      if (kDebugMode)
                        IconButton(
                          tooltip: 'Development preview',
                          icon: const Icon(Icons.widgets_outlined),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ComponentPreview(),
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: 'Appearance',
                        icon: const Icon(Icons.palette_outlined),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AppearanceScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimensions.screenPadding),
                    child: Column(
                      children: [
                        Text(
                          'You have pushed the button this many times:',
                          textAlign: TextAlign.center,
                          style: text.bodyLarge!.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppDimensions.space8),
                        Text('$_counter', style: text.displaySmall),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _incrementCounter,
          tooltip: 'Increment',
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}
