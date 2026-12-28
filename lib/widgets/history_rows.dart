import 'package:flutter/material.dart';
import '../l10n/localization_context.dart';
import '../theme/app_theme.dart';

/// The row that shows or hides what was already read, above the library.
class HistoryToggle extends StatelessWidget {
  final bool expanded;
  final String label;
  final VoidCallback onTap;

  const HistoryToggle({super.key, required this.expanded, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: context.colorTextSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            Icon(expanded ? Icons.expand_less : Icons.expand_more, color: context.colorTextSecondary, size: 20),
          ],
        ),
      ),
    );
  }
}

class HistoryLoadMore extends StatelessWidget {
  final VoidCallback onTap;

  const HistoryLoadMore({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) =>
      Center(child: TextButton(onPressed: onTap, child: Text(context.tr('common.loadMore'))));
}
