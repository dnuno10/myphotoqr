import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../models/album.dart';
import '../../services/album_service.dart';
import '../../services/memories_service.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/widgets/subscription_gate.dart';

/// Full-screen photo presentation of a year, a collection or one album.
class PresentationPage extends StatelessWidget {
  const PresentationPage({super.key, this.year, this.albumId, this.collectionId});

  final int? year;
  final String? albumId;
  final String? collectionId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SubscriptionGate(
        feature: 'Digital photo presentations',
        emoji: '🎞️',
        child: _Presentation(
          year: year,
          albumId: albumId,
          collectionId: collectionId,
        ),
      ),
    );
  }
}

class _Slide {
  const _Slide(this.photo, this.album);

  final MemoryPhoto photo;
  final Album? album;
}

class _Presentation extends StatefulWidget {
  const _Presentation({this.year, this.albumId, this.collectionId});

  final int? year;
  final String? albumId;
  final String? collectionId;

  @override
  State<_Presentation> createState() => _PresentationState();
}

class _PresentationState extends State<_Presentation>
    with SingleTickerProviderStateMixin {
  static const _slideDuration = Duration(seconds: 5);

  late final Future<List<_Slide>> _future = _load();
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: _slideDuration,
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    });

  final _focus = FocusNode();
  List<_Slide> _slides = const [];
  int _index = 0;
  bool _playing = true;
  bool _chrome = true;
  Timer? _hideChrome;

  Future<List<_Slide>> _load() async {
    final albums = (await AlbumService().getMyAlbums()).where((a) {
      if (widget.albumId != null) return a.id == widget.albumId;
      if (widget.collectionId != null) return a.collectionId == widget.collectionId;
      if (widget.year != null) return a.memoryDate.year == widget.year;
      return true;
    }).toList();

    final byId = {for (final a in albums) a.id: a};
    final photos = await MemoriesService().highlights(
      albums.map((a) => a.id).toList(),
      limit: 150,
    );
    // Chronological order tells the story better.
    photos.sort((a, b) {
      final da = byId[a.albumId]?.memoryDate ?? a.createdAt;
      final db = byId[b.albumId]?.memoryDate ?? b.createdAt;
      final c = da.compareTo(db);
      return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
    });

    final slides = photos.map((p) => _Slide(p, byId[p.albumId])).toList();
    if (mounted) {
      setState(() => _slides = slides);
      if (slides.isNotEmpty) {
        _progress.forward(from: 0);
        _precache(1);
      }
      _focus.requestFocus();
      _bumpChrome();
    }
    return slides;
  }

  void _precache(int i) {
    if (_slides.isEmpty || !mounted) return;
    final slide = _slides[i % _slides.length];
    precacheImage(CachedNetworkImageProvider(slide.photo.url), context);
  }

  void _go(int delta) {
    if (_slides.isEmpty) return;
    setState(() {
      _index = (_index + delta) % _slides.length;
      if (_index < 0) _index += _slides.length;
    });
    _precache(_index + 1);
    if (_playing) {
      _progress.forward(from: 0);
    } else {
      _progress.value = 0;
    }
  }

  void _next() => _go(1);

  void _togglePlay() {
    setState(() => _playing = !_playing);
    if (_playing) {
      _progress.forward();
    } else {
      _progress.stop();
    }
    _bumpChrome();
  }

  void _bumpChrome() {
    _hideChrome?.cancel();
    if (!_chrome) setState(() => _chrome = true);
    _hideChrome = Timer(const Duration(seconds: 3), () {
      if (mounted && _playing) setState(() => _chrome = false);
    });
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/memories?tab=recaps');
    }
  }

  @override
  void dispose() {
    _hideChrome?.cancel();
    _progress.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight) {
      _go(1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _go(-1);
    } else if (key == LogicalKeyboardKey.space) {
      _togglePlay();
    } else if (key == LogicalKeyboardKey.escape) {
      _close();
    } else {
      return KeyEventResult.ignored;
    }
    _bumpChrome();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_Slide>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
          );
        }
        if (_slides.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No photos to present yet.',
                  style: fvFont(size: 20, color: Colors.white),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _close,
                  child: Text('Go back', style: fvFont(color: Colors.white70)),
                ),
              ],
            ),
          );
        }

        final slide = _slides[_index];
        final album = slide.album;

        return Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _onKey,
          child: MouseRegion(
            onHover: (_) => _bumpChrome(),
            child: GestureDetector(
              onTap: _bumpChrome,
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v < -200) _go(1);
                if (v > 200) _go(-1);
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 900),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: _KenBurns(
                      key: ValueKey(slide.photo.id),
                      url: slide.photo.url,
                      progress: _progress,
                      reverse: _index.isOdd,
                    ),
                  ),
                  // Bottom gradient for legibility.
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.55, 1],
                          colors: [Colors.transparent, Colors.black87],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 32,
                    right: 32,
                    bottom: 40,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 500),
                      child: Column(
                        key: ValueKey('${album?.id}-${slide.photo.caption}'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (album != null)
                            Text(
                              '${(album.themeEmoji ?? '').isNotEmpty ? '${album.themeEmoji} ' : ''}${album.title}',
                              style: fvFont(
                                size: 34,
                                color: Colors.white,
                                letterSpacing: -0.8,
                              ),
                            ),
                          if ((slide.photo.caption ?? '').trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                slide.photo.caption!.trim(),
                                style: fvFont(size: 18, color: Colors.white70),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // Progress segments.
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 14,
                    child: AnimatedBuilder(
                      animation: _progress,
                      builder: (context, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (_index + _progress.value) / _slides.length,
                          minHeight: 3,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation(Colors.white),
                        ),
                      ),
                    ),
                  ),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: _chrome ? 1 : 0,
                    child: IgnorePointer(
                      ignoring: !_chrome,
                      child: Stack(
                        children: [
                          Positioned(
                            top: 30,
                            right: 20,
                            child: _RoundButton(
                              icon: Icons.close_rounded,
                              onTap: _close,
                            ),
                          ),
                          Positioned(
                            top: 34,
                            left: 24,
                            child: Text(
                              '${_index + 1} / ${_slides.length}',
                              style: fvFont(size: 15, color: Colors.white70),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 16),
                              child: _RoundButton(
                                icon: Icons.chevron_left_rounded,
                                onTap: () => _go(-1),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 16),
                              child: _RoundButton(
                                icon: Icons.chevron_right_rounded,
                                onTap: () => _go(1),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 28,
                            bottom: 40,
                            child: _RoundButton(
                              icon: _playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              onTap: _togglePlay,
                              big: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Slow zoom and pan while the slide is on screen.
class _KenBurns extends StatelessWidget {
  const _KenBurns({
    super.key,
    required this.url,
    required this.progress,
    required this.reverse,
  });

  final String url;
  final Animation<double> progress;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(progress.value);
        final scale = reverse ? 1.12 - 0.1 * t : 1.02 + 0.1 * t;
        final dx = (reverse ? -1 : 1) * 0.02 * (t - 0.5);
        return Transform.scale(
          scale: scale,
          child: FractionalTranslation(
            translation: Offset(dx, 0),
            child: child,
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Blurred fill behind portrait photos.
          CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            color: Colors.black54,
            colorBlendMode: BlendMode.darken,
            errorWidget: (_, __, ___) => const SizedBox.shrink(),
          ),
          CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.contain,
            errorWidget: (_, __, ___) => const Icon(
              Icons.broken_image_outlined,
              color: Colors.white38,
              size: 48,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatefulWidget {
  const _RoundButton({required this.icon, required this.onTap, this.big = false});

  final IconData icon;
  final VoidCallback onTap;
  final bool big;

  @override
  State<_RoundButton> createState() => _RoundButtonState();
}

class _RoundButtonState extends State<_RoundButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.big ? 64.0 : 48.0;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _hover ? 1.1 : 1,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: _hover ? Colors.white : Colors.white24,
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.icon,
              size: widget.big ? 34 : 28,
              color: _hover ? Colors.black : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
