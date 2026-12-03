import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/album.dart';
import '../../models/subscription.dart';
import '../../services/album_service.dart';
import '../../services/memories_service.dart';
import '../../services/subscription_service.dart';
import '../../shared/ui/app_snackbars.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/ui/safe_user_messages.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/subscription_gate.dart';

enum MemoriesTab { timeline, recaps, collections }

class MemoriesPage extends StatelessWidget {
  const MemoriesPage({super.key, this.initialTab, this.initialYear});

  final String? initialTab;
  final int? initialYear;

  @override
  Widget build(BuildContext context) {
    final tab = MemoriesTab.values.firstWhere(
      (t) => t.name == initialTab,
      orElse: () =>
          initialYear != null ? MemoriesTab.recaps : MemoriesTab.timeline,
    );
    return AppShell(
      current: ShellSection.memories,
      child: SubscriptionGate(
        feature: 'Your memories timeline, yearly recaps and family collections',
        emoji: '🕰️',
        child: _MemoriesBody(initialTab: tab, initialYear: initialYear),
      ),
    );
  }
}

class _MemoriesData {
  const _MemoriesData({
    required this.userId,
    required this.albums,
    required this.collections,
    required this.photos,
  });

  final String userId;
  final List<Album> albums;
  final List<AlbumCollection> collections;
  final List<MemoryPhoto> photos;

  List<MemoryPhoto> photosOf(String albumId) =>
      photos.where((p) => p.albumId == albumId).toList();

  List<int> get years {
    final set = albums.map((a) => a.memoryDate.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return set;
  }
}

class _MemoriesBody extends StatefulWidget {
  const _MemoriesBody({required this.initialTab, this.initialYear});

  final MemoriesTab initialTab;
  final int? initialYear;

  @override
  State<_MemoriesBody> createState() => _MemoriesBodyState();
}

class _MemoriesBodyState extends State<_MemoriesBody> {
  final _albums = AlbumService();
  final _memories = MemoriesService();
  late MemoriesTab _tab = widget.initialTab;
  late Future<_MemoriesData> _future = _load();
  String? _collectionFilter;
  int? _year;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
  }

  Future<_MemoriesData> _load() async {
    final profile = await _albums.getOrCreateCurrentUser();
    final results = await Future.wait([
      _albums.getMyAlbums(),
      _memories.collections(),
    ]);
    final albums = results[0] as List<Album>;
    final photos = await _memories.highlights(
      albums.map((a) => a.id).toList(),
      limit: 400,
    );
    return _MemoriesData(
      userId: profile['id'].toString(),
      albums: albums,
      collections: results[1] as List<AlbumCollection>,
      photos: photos,
    );
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: FvColors.bg,
      child: FutureBuilder<_MemoriesData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2.4),
            );
          }
          if (snap.hasError) {
            return ErrorView(
              message: safeUserErrorMessage(
                snap.error,
                fallback: 'We could not load your memories. Please try again.',
              ),
              onRetry: _reload,
            );
          }
          final data = snap.data!;

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final pad = wide ? 48.0 : 20.0;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(pad, 28, pad, 56),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1240),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const FvReveal(child: FvEyebrow('Memories')),
                        const SizedBox(height: 24),
                        FvReveal(
                          delay: 60,
                          child: FvTitle(
                            'Every moment, in one place.',
                            wide: wide,
                          ),
                        ),
                        const SizedBox(height: 24),
                        FvReveal(
                          delay: 120,
                          child: _Tabs(
                            value: _tab,
                            onChanged: (t) => setState(() => _tab = t),
                          ),
                        ),
                        const SizedBox(height: 28),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 320),
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween(
                                begin: const Offset(0, 0.03),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: switch (_tab) {
                            MemoriesTab.timeline => _Timeline(
                              key: const ValueKey('timeline'),
                              data: data,
                              collectionFilter: _collectionFilter,
                              onFilter: (id) =>
                                  setState(() => _collectionFilter = id),
                            ),
                            MemoriesTab.recaps => _Recaps(
                              key: const ValueKey('recaps'),
                              data: data,
                              year: _year ??
                                  (data.years.isEmpty ? null : data.years.first),
                              onYear: (y) => setState(() => _year = y),
                              wide: wide,
                            ),
                            MemoriesTab.collections => _Collections(
                              key: const ValueKey('collections'),
                              data: data,
                              onChanged: _reload,
                            ),
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _Tabs extends StatelessWidget {
  const _Tabs({required this.value, required this.onChanged});

  final MemoriesTab value;
  final ValueChanged<MemoriesTab> onChanged;

  @override
  Widget build(BuildContext context) {
    const items = [
      (MemoriesTab.timeline, 'Timeline', Icons.timeline_rounded),
      (MemoriesTab.recaps, 'Yearly recaps', Icons.auto_awesome_rounded),
      (MemoriesTab.collections, 'Family collections', Icons.folder_special_outlined),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (tab, label, icon) in items)
          _Chip(
            label: label,
            icon: icon,
            active: value == tab,
            onTap: () => onChanged(tab),
          ),
      ],
    );
  }
}

class _Chip extends StatefulWidget {
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
    this.color = FvColors.ink,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;
  final Color color;

  @override
  State<_Chip> createState() => _ChipState();
}

class _ChipState extends State<_Chip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.active ? Colors.white : FvColors.ink;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: widget.active
                ? widget.color
                : (_hover ? Colors.white : const Color(0xFFE6E6E8)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18, color: fg),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                style: fvFont(size: 15, weight: FontWeight.w600, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.emoji, required this.text, this.action});

  final String emoji;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: FvColors.line),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: fvFont(size: 17, color: FvColors.muted),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- timeline

class _Timeline extends StatelessWidget {
  const _Timeline({
    super.key,
    required this.data,
    required this.collectionFilter,
    required this.onFilter,
  });

  final _MemoriesData data;
  final String? collectionFilter;
  final ValueChanged<String?> onFilter;

  @override
  Widget build(BuildContext context) {
    final albums =
        data.albums
            .where(
              (a) =>
                  collectionFilter == null || a.collectionId == collectionFilter,
            )
            .toList()
          ..sort((a, b) => b.memoryDate.compareTo(a.memoryDate));

    final byYear = <int, List<Album>>{};
    for (final a in albums) {
      byYear.putIfAbsent(a.memoryDate.year, () => []).add(a);
    }

    var index = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.collections.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                label: 'All albums',
                active: collectionFilter == null,
                onTap: () => onFilter(null),
              ),
              for (final c in data.collections)
                _Chip(
                  label: '${c.emoji ?? '🗂️'} ${c.name}',
                  color: FvColors.fromHex(c.color),
                  active: collectionFilter == c.id,
                  onTap: () => onFilter(c.id),
                ),
            ],
          ),
          const SizedBox(height: 24),
        ],
        if (albums.isEmpty)
          _Empty(
            emoji: '📸',
            text: 'No memories here yet. Create an album to start your timeline.',
            action: FvOutlineButton(
              label: 'Create an album',
              dense: true,
              onTap: () => context.go('/create'),
            ),
          ),
        for (final entry in byYear.entries) ...[
          FvReveal(
            delay: 80,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14, top: 6),
              child: Row(
                children: [
                  Text(
                    '${entry.key}',
                    style: fvFont(size: 40, letterSpacing: -1.2),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    '${entry.value.length} ${entry.value.length == 1 ? 'event' : 'events'}',
                    style: fvFont(size: 16, color: FvColors.muted),
                  ),
                ],
              ),
            ),
          ),
          for (final album in entry.value)
            FvReveal(
              delay: 120 + (index++ % 8) * 70,
              child: _TimelineItem(
                album: album,
                photos: data.photosOf(album.id),
                color: FvColors.cards[(index - 1) % FvColors.cards.length],
                isLast: album == entry.value.last,
              ),
            ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.album,
    required this.photos,
    required this.color,
    required this.isLast,
  });

  final Album album;
  final List<MemoryPhoto> photos;
  final Color color;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat.yMMMMd().format(album.memoryDate);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                const SizedBox(height: 26),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: const Color(0xFFDADADF)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: FvHoverCard(
                color: color,
                radius: 22,
                onTap: () => context.go('/album/${album.id}'),
                builder: (hover) => Padding(
                  padding: const EdgeInsets.all(22),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              date,
                              style: fvFont(
                                size: 14,
                                color: Colors.white.withOpacity(0.85),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${(album.themeEmoji ?? '').isNotEmpty ? '${album.themeEmoji} ' : ''}${album.title}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: fvFont(
                                size: 24,
                                color: Colors.white,
                                weight: FontWeight.w600,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${album.totalPhotos} photos · ${album.totalVideos} videos · ${album.totalNotes} notes',
                              style: fvFont(size: 14.5, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      if (photos.isNotEmpty) ...[
                        const SizedBox(width: 16),
                        _PhotoStack(photos: photos.take(3).toList(), spread: hover),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fanned photo stack that opens up on hover.
class _PhotoStack extends StatelessWidget {
  const _PhotoStack({required this.photos, required this.spread});

  final List<MemoryPhoto> photos;
  final bool spread;

  @override
  Widget build(BuildContext context) {
    const size = 84.0;
    return SizedBox(
      width: size + 50,
      height: size + 10,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = photos.length - 1; i >= 0; i--)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              left: spread ? i * 26.0 : i * 10.0,
              top: 5,
              child: AnimatedRotation(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutBack,
                turns: spread ? (i - 1) * 0.02 : 0,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 10),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CachedNetworkImage(
                    imageUrl: photos[i].url,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) =>
                        const ColoredBox(color: Colors.white24),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ recaps

class _Recaps extends StatefulWidget {
  const _Recaps({
    super.key,
    required this.data,
    required this.year,
    required this.onYear,
    required this.wide,
  });

  final _MemoriesData data;
  final int? year;
  final ValueChanged<int> onYear;
  final bool wide;

  @override
  State<_Recaps> createState() => _RecapsState();
}

class _RecapsState extends State<_Recaps> {
  final _memories = MemoriesService();
  Future<List<MemoryNote>>? _notes;
  int? _notesYear;

  List<Album> get _albumsOfYear => widget.data.albums
      .where((a) => a.memoryDate.year == widget.year)
      .toList();

  @override
  Widget build(BuildContext context) {
    final year = widget.year;
    if (year == null) {
      return const _Empty(
        emoji: '🗓️',
        text: 'Your first yearly recap appears after your first album.',
      );
    }

    final albums = _albumsOfYear;
    if (_notesYear != year) {
      _notesYear = year;
      _notes = _memories.notes(albums.map((a) => a.id).toList(), limit: 6);
    }

    final ids = albums.map((a) => a.id).toSet();
    final photos = widget.data.photos
        .where((p) => ids.contains(p.albumId))
        .take(12)
        .toList();
    final totals = (
      photos: albums.fold<int>(0, (s, a) => s + a.totalPhotos),
      videos: albums.fold<int>(0, (s, a) => s + a.totalVideos),
      notes: albums.fold<int>(0, (s, a) => s + a.totalNotes),
    );

    final stats = [
      (FvColors.green, Icons.celebration_outlined, 'Events', albums.length),
      (FvColors.blue, Icons.photo_outlined, 'Photos', totals.photos),
      (FvColors.orange, Icons.videocam_outlined, 'Videos', totals.videos),
      (FvColors.charcoal, Icons.sticky_note_2_outlined, 'Notes', totals.notes),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final y in widget.data.years)
              _Chip(
                label: '$y',
                active: y == year,
                onTap: () => widget.onYear(y),
              ),
            const SizedBox(width: 8),
            FvOutlineButton(
              label: 'Play $year presentation',
              icon: Icons.play_arrow_rounded,
              dense: true,
              onTap: photos.isEmpty
                  ? null
                  : () => context.push('/memories/presentation?year=$year'),
            ),
          ],
        ),
        const SizedBox(height: 22),
        FvReveal(
          key: ValueKey('recap-title-$year'),
          child: Text(
            'Your $year in memories',
            style: fvFont(size: 34, letterSpacing: -1),
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 900 ? 4 : 2;
            final w = (c.maxWidth - 16 * (cols - 1)) / cols;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (var i = 0; i < stats.length; i++)
                  SizedBox(
                    width: w,
                    child: FvReveal(
                      key: ValueKey('stat-$year-$i'),
                      delay: 80 + i * 80,
                      child: FvHoverCard(
                        color: stats[i].$1,
                        builder: (hover) => SizedBox(
                          height: 190,
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(stats[i].$2, color: Colors.white),
                                    const SizedBox(width: 8),
                                    Text(
                                      stats[i].$3,
                                      style: fvFont(
                                        size: 19,
                                        weight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: FvCountUp(
                                    value: stats[i].$4.toDouble(),
                                    style: fvBigNumber(size: 58),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 30),
        if (photos.isNotEmpty) ...[
          Text('Best moments', style: fvFont(size: 24, weight: FontWeight.w600)),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 900 ? 6 : 3;
              final size = (c.maxWidth - 10 * (cols - 1)) / cols;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < photos.length; i++)
                    FvReveal(
                      key: ValueKey('photo-${photos[i].id}'),
                      delay: 200 + i * 40,
                      offset: 12,
                      child: _RecapPhoto(photo: photos[i], size: size),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 30),
        ],
        FutureBuilder<List<MemoryNote>>(
          future: _notes,
          builder: (context, snap) {
            final notes = snap.data ?? const [];
            if (notes.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Words from your people',
                  style: fvFont(size: 24, weight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (var i = 0; i < notes.length; i++)
                      FvReveal(
                        delay: 100 + i * 70,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 380),
                          child: Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: FvColors.line),
                            ),
                            child: Text(
                              '“${notes[i].message}”',
                              maxLines: 6,
                              overflow: TextOverflow.ellipsis,
                              style: fvFont(size: 16, height: 1.45),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RecapPhoto extends StatefulWidget {
  const _RecapPhoto({required this.photo, required this.size});

  final MemoryPhoto photo;
  final double size;

  @override
  State<_RecapPhoto> createState() => _RecapPhotoState();
}

class _RecapPhotoState extends State<_RecapPhoto> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        width: widget.size,
        height: widget.size,
        transform: Matrix4.translationValues(0, _hover ? -4 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_hover ? 0.2 : 0),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: AnimatedScale(
          scale: _hover ? 1.08 : 1,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          child: CachedNetworkImage(
            imageUrl: widget.photo.url,
            fit: BoxFit.cover,
            errorWidget: (_, __, ___) =>
                const ColoredBox(color: Color(0xFFE6E6E8)),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- collections

class _Collections extends StatefulWidget {
  const _Collections({super.key, required this.data, required this.onChanged});

  final _MemoriesData data;
  final VoidCallback onChanged;

  @override
  State<_Collections> createState() => _CollectionsState();
}

class _CollectionsState extends State<_Collections> {
  final _memories = MemoriesService();
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      context.showTopRightSnackBar(success, type: ToastType.success);
      widget.onChanged();
    } catch (e) {
      if (!mounted) return;
      context.showTopRightSnackBar(
        subscriptionErrorMessage(e) ??
            safeUserErrorMessage(e, fallback: 'Something went wrong. Try again.'),
        type: ToastType.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final result = await showDialog<(String, String, String)>(
      context: context,
      builder: (_) => const _CollectionDialog(),
    );
    if (result == null) return;
    await _run(
      () => _memories.createCollection(
        userId: widget.data.userId,
        name: result.$1,
        emoji: result.$2,
        color: result.$3,
      ),
      'Collection created.',
    );
  }

  Future<void> _edit(AlbumCollection c) async {
    final result = await showDialog<(String, String, String)>(
      context: context,
      builder: (_) => _CollectionDialog(initial: c),
    );
    if (result == null) return;
    await _run(
      () => _memories.renameCollection(c.id, name: result.$1, emoji: result.$2),
      'Collection updated.',
    );
  }

  Future<void> _delete(AlbumCollection c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${c.name}"?'),
        content: const Text(
          'The albums inside are not deleted. They just leave this collection.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete collection'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => _memories.deleteCollection(c.id), 'Collection deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final unsorted = data.albums.where((a) => a.collectionId == null).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Group your albums into family collections.',
                style: fvFont(size: 17, color: FvColors.muted),
              ),
            ),
            FvOutlineButton(
              label: 'New collection',
              icon: Icons.add_rounded,
              dense: true,
              onTap: _busy ? null : _create,
            ),
          ],
        ),
        const SizedBox(height: 22),
        if (data.collections.isEmpty)
          const _Empty(
            emoji: '🗂️',
            text: 'Create collections like "Weddings", "Kids" or "Grandma\'s '
                'birthdays" and move albums into them.',
          ),
        for (var i = 0; i < data.collections.length; i++)
          FvReveal(
            delay: 60 + i * 70,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _CollectionCard(
                collection: data.collections[i],
                albums: data.albums
                    .where((a) => a.collectionId == data.collections[i].id)
                    .toList(),
                data: data,
                busy: _busy,
                onEdit: () => _edit(data.collections[i]),
                onDelete: () => _delete(data.collections[i]),
                onMove: (album, target) => _run(
                  () => _memories.moveAlbumToCollection(album.id, target),
                  'Album moved.',
                ),
              ),
            ),
          ),
        if (unsorted.isNotEmpty && data.collections.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Not in a collection',
            style: fvFont(size: 22, weight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final a in unsorted)
                _AlbumPill(
                  album: a,
                  collections: data.collections,
                  busy: _busy,
                  onMove: (target) => _run(
                    () => _memories.moveAlbumToCollection(a.id, target),
                    'Album moved.',
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.collection,
    required this.albums,
    required this.data,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
    required this.onMove,
  });

  final AlbumCollection collection;
  final List<Album> albums;
  final _MemoriesData data;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final void Function(Album album, String? target) onMove;

  @override
  Widget build(BuildContext context) {
    final color = FvColors.fromHex(collection.color);
    final cover = albums
        .expand((a) => data.photosOf(a.id).take(1))
        .take(3)
        .toList();

    return FvHoverCard(
      color: color,
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedScale(
                  scale: hover ? 1.15 : 1,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutBack,
                  child: Text(
                    collection.emoji ?? '🗂️',
                    style: const TextStyle(fontSize: 30),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        collection.name,
                        style: fvFont(
                          size: 26,
                          color: Colors.white,
                          weight: FontWeight.w600,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text(
                        '${albums.length} ${albums.length == 1 ? 'album' : 'albums'}',
                        style: fvFont(size: 15, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                if (cover.isNotEmpty) _PhotoStack(photos: cover, spread: hover),
                PopupMenuButton<String>(
                  enabled: !busy,
                  iconColor: Colors.white,
                  onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            if (albums.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in albums)
                    _AlbumPill(
                      album: a,
                      collections: data.collections,
                      busy: busy,
                      onDark: true,
                      onMove: (target) => onMove(a, target),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AlbumPill extends StatelessWidget {
  const _AlbumPill({
    required this.album,
    required this.collections,
    required this.busy,
    required this.onMove,
    this.onDark = false,
  });

  final Album album;
  final List<AlbumCollection> collections;
  final bool busy;
  final bool onDark;
  final ValueChanged<String?> onMove;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      enabled: !busy,
      tooltip: 'Move to collection',
      onSelected: (v) => onMove(v == '__none' ? null : v),
      itemBuilder: (_) => [
        const PopupMenuItem(enabled: false, child: Text('Move to...')),
        for (final c in collections)
          if (c.id != album.collectionId)
            PopupMenuItem(value: c.id, child: Text('${c.emoji ?? '🗂️'} ${c.name}')),
        if (album.collectionId != null)
          const PopupMenuItem(value: '__none', child: Text('Remove from collection')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: onDark ? Colors.white.withOpacity(0.16) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: onDark ? null : Border.all(color: FvColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${(album.themeEmoji ?? '').isNotEmpty ? '${album.themeEmoji} ' : ''}${album.title}',
              style: fvFont(
                size: 14,
                weight: FontWeight.w600,
                color: onDark ? Colors.white : FvColors.ink,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.swap_horiz_rounded,
              size: 16,
              color: onDark ? Colors.white70 : FvColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _CollectionDialog extends StatefulWidget {
  const _CollectionDialog({this.initial});

  final AlbumCollection? initial;

  @override
  State<_CollectionDialog> createState() => _CollectionDialogState();
}

class _CollectionDialogState extends State<_CollectionDialog> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _emoji = TextEditingController(text: widget.initial?.emoji ?? '👨‍👩‍👧');
  late String _color = widget.initial?.color ?? '#2456F5';

  static const _colors = ['#2456F5', '#5EC47E', '#E08832', '#474542', '#77CC3E', '#5B4CF0'];

  @override
  void dispose() {
    _name.dispose();
    _emoji.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    return AlertDialog(
      title: Text(editing ? 'Edit collection' : 'New family collection'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 72,
                  child: TextField(
                    controller: _emoji,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22),
                    decoration: const InputDecoration(labelText: 'Emoji'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: true,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'e.g. Weddings',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            if (!editing) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                children: [
                  for (final c in _colors)
                    GestureDetector(
                      onTap: () => setState(() => _color = c),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: FvColors.fromHex(c),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _color == c ? FvColors.ink : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context, (name, _emoji.text.trim(), _color));
          },
          child: Text(editing ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
