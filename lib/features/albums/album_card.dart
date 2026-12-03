import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/album.dart';
import '../../shared/ui/color_utils.dart';
import '../../shared/ui/event_icons.dart';
import '../../shared/ui/forever_style.dart';

/// Flat white panel with a thin border (pricing style, no shadows).
class DashCard extends StatelessWidget {
  const DashCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(26),
    this.color = Colors.white,
    this.borderColor = FvColors.line,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: child,
    );
  }
}

class AlbumCard extends StatelessWidget {
  const AlbumCard({super.key, required this.album, required this.onTap});

  final Album album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isProtected = album.guestAccessCodeEnabled;
    final accent = (album.themeColor).toColorOr(FvColors.indigo);
    final description = album.description?.trim();
    final active = album.status.trim().toLowerCase() == 'active';

    return FvHoverCard(
      color: Colors.white,
      borderColor: FvColors.line,
      onTap: onTap,
      builder: (hover) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedRotation(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  turns: hover ? -0.04 : 0,
                  child: FvIconTile(
                    icon: iconForEventType(album.eventType),
                    color: accent,
                  ),
                ),
                const Spacer(),
                _StatusPill(
                  text: _formatStatus(album.status),
                  color: active ? FvColors.green : FvColors.charcoal,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              album.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: fvFont(
                size: 24,
                weight: FontWeight.w600,
                height: 1.1,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description == null || description.isEmpty
                  ? 'Ready to share with guests.'
                  : description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: fvFont(size: 15, color: FvColors.muted, height: 1.4),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.only(top: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: FvColors.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _AlbumMiniStat(
                      label: 'Photos',
                      value: album.totalPhotos,
                    ),
                  ),
                  Expanded(
                    child: _AlbumMiniStat(
                      label: 'Videos',
                      value: album.totalVideos,
                    ),
                  ),
                  Expanded(
                    child: _AlbumMiniStat(
                      label: 'Audios',
                      value: album.totalAudios,
                    ),
                  ),
                  Expanded(
                    child: _AlbumMiniStat(
                      label: 'Notes',
                      value: album.totalNotes,
                    ),
                  ),
                  if (isProtected)
                    const Tooltip(
                      message: 'Protected with an access code',
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 18,
                        color: FvColors.ink,
                      ),
                    ),
                  AnimatedPadding(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.only(left: hover ? 12 : 6),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 19,
                      color: FvColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatStatus(String value) {
    final normalized = value.trim().toLowerCase();

    if (normalized.isEmpty) return 'Draft';
    if (normalized == 'active') return 'Active';
    if (normalized == 'draft') return 'Draft';
    if (normalized == 'paused') return 'Paused';
    if (normalized == 'archived') return 'Archived';

    return normalized[0].toUpperCase() + normalized.substring(1);
  }
}

class _AlbumMiniStat extends StatelessWidget {
  const _AlbumMiniStat({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FvCountUp(
          value: value.toDouble(),
          style: fvFont(
            size: 22,
            weight: FontWeight.w500,
            height: 1,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: fvFont(
            size: 13,
            weight: FontWeight.w500,
            color: FvColors.muted,
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: fvFont(size: 13, weight: FontWeight.w700, color: Colors.white),
      ),
    );
  }
}

class AlbumGrid extends StatelessWidget {
  const AlbumGrid({super.key, required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      clipBehavior: Clip.none,
      padding: const EdgeInsets.only(top: 8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 400,
        mainAxisExtent: 262,
        crossAxisSpacing: 18,
        mainAxisSpacing: 18,
      ),
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return FvReveal(
          delay: 80 + (index % 9) * 60,
          child: AlbumCard(
            album: album,
            onTap: () => context.go('/album/${album.id}'),
          ),
        );
      },
    );
  }
}
