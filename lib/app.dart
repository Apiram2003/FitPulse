import 'package:flutter/material.dart';

import 'core/constants/app_dimensions.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_typography.dart';

class FitPulseApp extends StatelessWidget {
  const FitPulseApp({super.key});

  @override
  Widget build(BuildContext context) {
    const title = 'FitPulse';
    return MaterialApp(
      title: title,
      theme: ThemeData(
        fontFamily: AppTypography.fontFamily,
        textTheme: AppTypography.textTheme,
        scaffoldBackgroundColor: AppColors.lightBackground,
      ),
      home: const _CounterPage(title: title),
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
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: AppColors.lightSurface,
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.screenPadding),
                child: Text(
                  widget.title,
                  style: text.headlineMedium!.copyWith(
                    color: AppColors.lightPrimaryText,
                  ),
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
                          color: AppColors.lightSecondaryText,
                        ),
                      ),
                      const SizedBox(height: AppDimensions.space8),
                      Text(
                        '$_counter',
                        style: text.displaySmall!.copyWith(
                          color: AppColors.lightPrimaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppDimensions.screenPadding),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FloatingActionButton(
                  backgroundColor: AppColors.lightButton,
                  foregroundColor: AppColors.lightButtonText,
                  onPressed: _incrementCounter,
                  tooltip: 'Increment',
                  child: const Icon(Icons.add),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
