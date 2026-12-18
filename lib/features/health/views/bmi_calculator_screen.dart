import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../models/bmi_calculator.dart';
import '../models/weight_record.dart';
import '../viewmodels/weight_viewmodel.dart';

/// Temporary adult BMI calculator accessible to both Guest and Authenticated
/// users without persisting calculator inputs to Firestore.
class BmiCalculatorScreen extends StatefulWidget {
  const BmiCalculatorScreen({super.key});

  @override
  State<BmiCalculatorScreen> createState() => _BmiCalculatorScreenState();
}

class _BmiCalculatorScreenState extends State<BmiCalculatorScreen> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _heightCtrl;
  BmiResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    final vm = context.read<WeightViewModel?>();
    final w = (vm != null && !vm.isGuest) ? vm.latestRecord?.weightKg : null;
    final h = (vm != null && !vm.isGuest) ? vm.profileHeightCm : null;
    _weightCtrl = TextEditingController(
      text: w == null ? '' : w.toStringAsFixed(1),
    );
    _heightCtrl = TextEditingController(
      text: h == null ? '' : h.toStringAsFixed(1),
    );
    if (w != null && h != null) {
      _result = BmiCalculator.calculate(weightKg: w, heightCm: h);
    }
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    super.dispose();
  }

  void _calculate() {
    final w = double.tryParse(_weightCtrl.text.trim());
    final h = double.tryParse(_heightCtrl.text.trim());
    if (w == null || !w.isFinite || w <= 0 || w > WeightRecord.maxWeightKg) {
      setState(() {
        _error = 'Enter a valid positive weight (up to 500 kg).';
        _result = null;
      });
      return;
    }
    if (h == null || !h.isFinite || h <= 0 || h > WeightRecord.maxHeightCm) {
      setState(() {
        _error = 'Enter a valid positive height (up to 300 cm).';
        _result = null;
      });
      return;
    }
    setState(() {
      _error = null;
      _result = BmiCalculator.calculate(weightKg: w, heightCm: h);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('BMI Calculator')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          Text(
            'Calculate temporary adult BMI using metric units (kg and cm). Values entered here are not saved.',
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppDimensions.space16),
          TextField(
            controller: _weightCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Weight (kg)'),
          ),
          const SizedBox(height: AppDimensions.space12),
          TextField(
            controller: _heightCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Height (cm)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppDimensions.space12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: AppDimensions.space16),
          AppButton(label: 'Calculate BMI', onPressed: _calculate),
          if (_result != null) ...[
            const SizedBox(height: AppDimensions.space16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('BMI Result', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    _result!.formattedBmi,
                    style: theme.textTheme.headlineMedium!.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  Chip(label: Text(_result!.classification.label)),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    BmiCalculator.disclaimer,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppDimensions.space16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Adult BMI Classifications',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space8),
                for (final c in BmiClassification.values)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppDimensions.space4,
                    ),
                    child: Text('${c.label}: ${c.rangeLabel}'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
