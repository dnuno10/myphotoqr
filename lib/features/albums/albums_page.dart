import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/album.dart';
import '../../services/album_service.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/ui/safe_user_messages.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import 'album_card.dart';

class AlbumsPage extends StatefulWidget {
  const AlbumsPage({super.key});

  @override
  State<AlbumsPage> createState() => _AlbumsPageState();
}

enum _Filter { all, active, other }

class _AlbumsPageState extends State<AlbumsPage> {
  late final Future<List<Album>> _future = AlbumService().getMyAlbums();
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    return AppShell(
      current: ShellSection.albums,
      child: FutureBuilder<List<Album>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          if (snapshot.hasError) {
            return ErrorView(
              message: safeUserErrorMessage(
                snapshot.error,
                fallback: 'We could not load your albums. Please try again.',
              ),
            );
          }

          final albums = snapshot.data ?? [];
          final active = albums.where((a) => a.status == 'active').toList();
          final other = albums.where((a) => a.status != 'active').toList();
          final shown = switch (_filter) {
            _Filter.all => albums,
            _Filter.active => active,
            _Filter.other => other,
          };
          final media = albums.fold<int>(
            0,
            (s, a) => s + a.totalPhotos + a.totalVideos,
          );
          final notes = albums.fold<int>(
            0,
            (s, a) => s + a.totalNotes + a.totalAudios,
          );

          return FvPage(
            builder: (context, wide) => [
              const FvReveal(child: FvEyebrow('Albums')),
              const SizedBox(height: 28),
              FvReveal(
                delay: 80,
                child: FvPageHeader(
                  wide: wide,
                  title: 'All your events, in one place.',
                  lead:
                      'Open an album to manage uploads, QR access and guest '
                      'memories. Every album keeps its own link and QR code.',
                  action: FvOutlineButton(
                    label: 'Create album',
                    icon: Icons.add_rounded,
                    onTap: () => context.go('/create'),
                  ),
                ),
              ),
              const SizedBox(height: 36),
              FvGridRow(
                children: [
                  FvMetricCard(
                    label: 'Albums',
                    icon: Icons.photo_library_outlined,
                    color: FvColors.blue,
                    value: albums.length.toDouble(),
                    caption: 'created on your account',
                  ),
                  FvMetricCard(
                    label: 'Active',
                    icon: Icons.bolt_rounded,
                    color: FvColors.green,
                    value: active.length.toDouble(),
                    caption: 'receiving guest uploads now',
                  ),
                  FvMetricCard(
                    label: 'Media',
                    icon: Icons.perm_media_outlined,
                    color: FvColors.orange,
                    value: media.toDouble(),
                    caption: 'photos and videos collected',
                  ),
                  FvMetricCard(
                    label: 'Messages',
                    icon: Icons.chat_bubble_outline_rounded,
                    color: FvColors.charcoal,
                    value: notes.toDouble(),
                    caption: 'notes and audios from guests',
                  ),
                ],
              ),
              const SizedBox(height: 56),
              FvReveal(
                delay: 300,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const FvEyebrow('Your albums'),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'All · ${albums.length}',
                      selected: _filter == _Filter.all,
                      onTap: () => setState(() => _filter = _Filter.all),
                    ),
                    _FilterChip(
                      label: 'Active · ${active.length}',
                      selected: _filter == _Filter.active,
                      onTap: () => setState(() => _filter = _Filter.active),
                    ),
                    _FilterChip(
                      label: 'Others · ${other.length}',
                      selected: _filter == _Filter.other,
                      onTap: () => setState(() => _filter = _Filter.other),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (albums.isEmpty)
                FvReveal(delay: 360, child: _EmptyAlbums(wide: wide))
              else if (shown.isEmpty)
                FvReveal(
                  delay: 120,
                  child: DashCard(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'No albums in this view.',
                      style: fvFont(size: 17, color: FvColors.muted),
                    ),
                  ),
                )
              else
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: AlbumGrid(key: ValueKey(_filter), albums: shown),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatefulWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: sel
                ? FvColors.ink
                : (_hover ? FvColors.soft : Colors.white),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: sel || _hover ? FvColors.ink : FvColors.line,
              width: 1.2,
            ),
          ),
          child: Text(
            widget.label,
            style: fvFont(
              size: 14.5,
              weight: FontWeight.w600,
              color: sel ? Colors.white : FvColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyAlbums extends StatelessWidget {
  const _EmptyAlbums({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    return FvHoverCard(
      color: FvColors.indigo,
      onTap: () => context.go('/create'),
      builder: (hover) => Padding(
        padding: EdgeInsets.all(wide ? 40 : 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FvIconTile(
              icon: Icons.photo_library_outlined,
              onColor: true,
              size: 52,
            ),
            const SizedBox(height: 22),
            Text(
              'No albums yet',
              style: fvFont(
                size: wide ? 40 : 30,
                weight: FontWeight.w500,
                color: Colors.white,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Create your first album, print the QR and let your guests do '
              'the rest.',
              style: fvFont(
                size: 17,
                color: Colors.white.withOpacity(0.9),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 26),
            SizedBox(
              width: 300,
              child: FvSolidButton(
                label: 'Create your first album',
                hover: hover,
                background: Colors.white,
                foreground: FvColors.indigo,
                onTap: () => context.go('/create'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
