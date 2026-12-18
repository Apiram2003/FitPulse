import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';

class HelpFaqItem {
  const HelpFaqItem({
    required this.category,
    required this.question,
    required this.answer,
    this.route,
    this.routeLabel,
  });

  final String category;
  final String question;
  final String answer;
  final String? route;
  final String? routeLabel;
}

/// M08.2 Offline searchable Help Centre covering all 12 categories.
class HelpCentreScreen extends StatefulWidget {
  const HelpCentreScreen({super.key});

  static const List<HelpFaqItem> faqs = [
    HelpFaqItem(
      category: 'Getting Started',
      question: 'How do I start using FitPulse?',
      answer:
          'You can explore local sample data in Guest Mode or create an account, verify your email, and complete Profile Setup to track personal records.',
    ),
    HelpFaqItem(
      category: 'Account and Security',
      question: 'How do I change or reset my password?',
      answer:
          'Authenticated users can change their password in Account Security (requires current password reauthentication and an online connection) or send a password reset email.',
    ),
    HelpFaqItem(
      category: 'Workout Management',
      question: 'How are completed workouts counted?',
      answer:
          'Only completed workout sessions count toward Daily Goal Progress and Analytics. Cancelled, skipped, and partially completed sessions are excluded from completed totals.',
      route: AppRoutes.workoutTemplates,
      routeLabel: 'Open Workout Templates',
    ),
    HelpFaqItem(
      category: 'Nutrition Tracking',
      question: 'How are meal calories and macros calculated?',
      answer:
          'Meal records scale bundled or custom food nutrition values by gram quantity. Unconsumed meal plans are excluded from daily totals, and missing fibre values are never fabricated.',
      route: AppRoutes.foodLibrary,
      routeLabel: 'Open Food Library',
    ),
    HelpFaqItem(
      category: 'Weight and BMI',
      question: 'Is BMI a medical diagnosis?',
      answer:
          'No. FitPulse calculates adult BMI as a general screening indicator only. Historical weight records preserve their recorded height snapshots.',
      route: AppRoutes.bmiCalculator,
      routeLabel: 'Open BMI Calculator',
    ),
    HelpFaqItem(
      category: 'Water Intake',
      question: 'How do quick-add and custom bottles work?',
      answer:
          'Use presets (150, 250, 500, 750 ml), custom amounts, or your device-local custom bottle capacity on the Water Intake screen.',
      route: AppRoutes.waterDashboard,
      routeLabel: 'Open Water Intake',
    ),
    HelpFaqItem(
      category: 'Sleep Tracking',
      question: 'How are overnight sleep sessions attributed?',
      answer:
          'Sleep duration is calculated from bedtime to wake-up timestamps minus awake minutes, attributed to the local wake-up date, with overlapping intervals merged.',
      route: AppRoutes.sleepDashboard,
      routeLabel: 'Open Sleep Tracking',
    ),
    HelpFaqItem(
      category: 'Fitness Goals',
      question: 'What goal types are supported?',
      answer:
          'You can create Workout, Nutrition, Hydration, Sleep, and Weight goals using minimum, maximum, target, or range comparisons.',
      route: AppRoutes.goals,
      routeLabel: 'Open Fitness Goals',
    ),
    HelpFaqItem(
      category: 'Daily Goal Progress',
      question: 'How is Daily Goal Progress calculated?',
      answer:
          'Daily Goal Progress divides achieved applicable categories (Workout, Nutrition, Hydration, Sleep) by total applicable categories. Paused goals, rest days, and long-term Weight goals are excluded, and N/A is shown when no categories apply.',
      route: AppRoutes.goals,
      routeLabel: 'View Daily Goal Progress',
    ),
    HelpFaqItem(
      category: 'Analytics',
      question: 'Which periods can I inspect in Analytics?',
      answer:
          'Analytics supports 7D, 30D, 90D, and validated Custom date ranges, computing statistics dynamically from your recorded module data.',
      route: AppRoutes.analytics,
      routeLabel: 'Open Analytics',
    ),
    HelpFaqItem(
      category: 'Offline and Synchronisation',
      question: 'What happens when I log records offline?',
      answer:
          'Firestore caches eligible changes locally and displays a Pending changes indicator until connectivity returns and the server acknowledges the writes.',
    ),
    HelpFaqItem(
      category: 'Privacy and Data',
      question: 'How can I request account and data deletion?',
      answer:
          'Personal records are retained while your account is active. You may request manual account and data deletion by emailing apiram0905@gmail.com.',
      route: AppRoutes.privacyPolicy,
      routeLabel: 'View Privacy Policy',
    ),
  ];

  @override
  State<HelpCentreScreen> createState() => _HelpCentreScreenState();
}

class _HelpCentreScreenState extends State<HelpCentreScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? HelpCentreScreen.faqs
        : HelpCentreScreen.faqs.where((f) {
            return f.category.toLowerCase().contains(q) ||
                f.question.toLowerCase().contains(q) ||
                f.answer.toLowerCase().contains(q);
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Help Centre')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: const InputDecoration(
              labelText: 'Search FAQs',
              hintText: 'Search workout, sleep, offline, BMI...',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: AppDimensions.space12),
          if (filtered.isEmpty)
            const EmptyStateWidget(
              icon: Icons.help_outline,
              title: 'No matching FAQs',
              description: 'Try another keyword such as sleep, water, or goals.',
            )
          else
            for (final item in filtered) ...[
              AppCard(
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(
                    bottom: AppDimensions.space8,
                  ),
                  title: Text(item.question, style: theme.textTheme.titleSmall),
                  subtitle: Text(
                    item.category,
                    style: theme.textTheme.labelSmall,
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(item.answer, style: theme.textTheme.bodyMedium),
                    ),
                    if (item.route != null && item.routeLabel != null) ...[
                      const SizedBox(height: AppDimensions.space8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () =>
                              Navigator.of(context).pushNamed(item.route!),
                          child: Text(item.routeLabel!),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.space8),
            ],
        ],
      ),
    );
  }
}
