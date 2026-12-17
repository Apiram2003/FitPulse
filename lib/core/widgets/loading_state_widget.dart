import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';

class LoadingStateWidget extends StatelessWidget {
  const LoadingStateWidget({super.key, this.message});
  final String? message;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(
          semanticsLabel: message == null ? 'Loading' : null,
        ),
        if (message != null) ...[
          const SizedBox(height: AppDimensions.space12),
          Text(message!, textAlign: TextAlign.center),
        ],
      ],
    ),
  );
}
