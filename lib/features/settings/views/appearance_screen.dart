import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../viewmodels/theme_viewmodel.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ThemeViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          children: [
            for (final (mode, label, icon) in const [
              (ThemeMode.light, 'Light Mode', Icons.light_mode_outlined),
              (ThemeMode.dark, 'Dark Mode', Icons.dark_mode_outlined),
            ])
              Card(
                child: ListTile(
                  leading: Icon(icon),
                  title: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  selected: vm.mode == mode,
                  trailing: Icon(
                    vm.mode == mode
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                  ),
                  onTap: () async {
                    final saved = await vm.select(mode);
                    if (!saved && context.mounted && vm.mode == mode) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Could not save appearance. This change may be lost on restart.',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
