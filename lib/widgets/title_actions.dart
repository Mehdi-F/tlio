import 'package:flutter/material.dart';

import '../l10n/localization_context.dart';
import '../models/library_item.dart';
import '../theme/app_theme.dart';

/// Favourite and menu, once a title is in the library.
List<Widget> titleActions(
  BuildContext context, {
  required LibraryItem? item,
  required VoidCallback onFavorite,
  required VoidCallback onRemove,
}) {
  if (item == null) return const [];
  return [
    IconButton(
      isSelected: item.favorite,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
        child: Icon(
          item.favorite ? Icons.favorite : Icons.favorite_border,
          key: ValueKey(item.favorite),
          color: item.favorite ? const Color(0xFFD8463A) : null,
        ),
      ),
      onPressed: onFavorite,
    ),
    PopupMenuButton<void>(
      icon: const Icon(Icons.more_vert),
      color: context.colorSurface,
      itemBuilder: (context) => [
        PopupMenuItem(onTap: onRemove, child: Text(context.tr('detail.removeFromLibrary'))),
      ],
    ),
  ];
}

class LoadFailed extends StatelessWidget {
  final VoidCallback onRetry;

  const LoadFailed({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Text(
              context.tr('detail.loadError'),
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colorTextSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: Text(context.tr('common.retry'))),
          ],
        ),
      );
}
