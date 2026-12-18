import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../health/models/bmi_calculator.dart';

/// M08.2 About FitPulse & Privacy/Data Management summary screen.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String appVersion = '1.0.0+1';
  static const String developerName = 'R. Apiram';
  static const String developerEmail = 'apiram0905@gmail.com';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('About FitPulse')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FitPulse', style: theme.textTheme.headlineSmall),
                const SizedBox(height: AppDimensions.space4),
                Text('Version $appVersion', style: theme.textTheme.bodySmall),
                const SizedBox(height: AppDimensions.space8),
                const Text(
                  'FitPulse is an individual university Mobile Application Development coursework project for tracking workouts, nutrition, body weight & BMI, water intake, sleep, and fitness goals.',
                ),
                const SizedBox(height: AppDimensions.space8),
                const Text('Developer: $developerName'),
                const Text('Contact: $developerEmail'),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Technology & Privacy Overview',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space8),
                const Text(
                  'Built with Flutter, Material 3, Provider MVVM, Firebase Authentication, and Cloud Firestore with local offline caching. Guest Mode uses local fictional sample data without Firebase Anonymous Authentication.',
                ),
                const SizedBox(height: AppDimensions.space8),
                const Text(
                  'Personal account data is retained while your account remains active. Until automated deletion is added, you can request manual account and associated data deletion by emailing apiram0905@gmail.com.',
                ),
                const SizedBox(height: AppDimensions.space8),
                Wrap(
                  spacing: AppDimensions.space8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.privacyPolicy),
                      child: const Text('Privacy Policy (v1.0)'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.termsOfService),
                      child: const Text('Terms of Service (v1.0)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Health Disclaimers', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                const Text(
                  '• General Health: FitPulse is for educational and personal tracking purposes only and does not provide medical advice or diagnosis.',
                ),
                const SizedBox(height: AppDimensions.space4),
                const Text(
                  '• Nutrition Estimates: Food values and calorie estimates are informational and not laboratory-verified medical guidance.',
                ),
                const SizedBox(height: AppDimensions.space4),
                Text('• Adult BMI: ${BmiCalculator.disclaimer}'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
