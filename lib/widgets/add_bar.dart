import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// "Add to my library", at the bottom of the page of a title that isn't in
/// it yet.
class AddBar extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const AddBar({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [context.colorBackground.withValues(alpha: 0), context.colorBackground],
            stops: const [0, .45],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: FilledButton.icon(onPressed: onTap, icon: const Icon(Icons.add), label: Text(label)),
          ),
        ),
      );
}
