import 'package:flutter/material.dart';
import '../logic/progress.dart';
import '../shelf/cover.dart';
import '../shelf/shelf.dart';
import '../theme/app_theme.dart';

/// A title in a list: its cover, its name in full, and what there is to say
/// about it.
class MediaTile extends StatelessWidget {
  final TitleInfo info;

  /// Another cover than the title's: that of one volume.
  final String? coverUrl;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const MediaTile({super.key, required this.info, required this.onTap, this.coverUrl, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final secondary = TextStyle(color: context.colorTextSecondary, fontSize: 14);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(shelfMargin, 8, 12, 8),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 72,
              decoration: const BoxDecoration(
                boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 3, offset: Offset(0, 1))],
              ),
              child: CoverFront(url: coverUrl ?? info.coverUrl, title: info.title),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    info.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, height: 1.2),
                  ),
                  if (info.author case final author? when author.isNotEmpty) Text(author, style: secondary),
                  if (subtitle case final text? when text.isNotEmpty) Text(text, style: secondary),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
