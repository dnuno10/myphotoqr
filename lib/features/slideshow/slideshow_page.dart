import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../core/supabase_client.dart';
import '../../models/album.dart';
import '../../models/media_upload.dart';
import '../../models/note.dart';
import '../../models/slideshow_settings.dart';
import '../../services/album_service.dart';
import '../../services/guest_session_service.dart';
import '../../services/slideshow_settings_service.dart';
import '../../services/upload_service.dart';
import '../../shared/ui/color_utils.dart';
import '../../shared/ui/event_icons.dart';
import '../../shared/ui/safe_user_messages.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/logo_mark.dart';
import '../../shared/widgets/saas_surface.dart';

class SlideshowPage extends StatefulWidget {
  const SlideshowPage({super.key, required this.slug, this.nextLocation});

  final String slug;
  final String? nextLocation;

  @override
  State<SlideshowPage> createState() => _SlideshowPageState();
}

class _SlideshowPageState extends State<SlideshowPage> {
  final _service = AlbumService();
  final _slideshowSettingsService = SlideshowSettingsService();
  final _guestSessionService = GuestSessionService();
  final _uploadService = UploadService();
  final _focusNode = FocusNode();

  Album? _album;
  SlideshowSettings? _settings;
  bool _accessGranted = false;
  bool _unlocking = false;
  final _codeCtrl = TextEditingController();
  final Map<String, MediaUpload> _mediaById = {};
  final Map<String, MemoryNote> _notesById = {};
  final List<_SlideContent> _queue = [];
  int _index = 0;
  Timer? _timer;
  Timer? _pollTimer;
  StreamSubscription<List<Map<String, dynamic>>>? _mediaSub;
  StreamSubscription<List<Map<String, dynamic>>>? _notesSub;
  Object? _error;

  /// Items that arrived while the display was open: shown next, in order.
  final List<String> _fresh = [];
  final Set<String> _freshShown = {};
  bool _mediaPrimed = false;
  bool _notesPrimed = false;
  DateTime _slideStartedAt = DateTime.now();
  bool _muted = true;
  bool _live = false;

  static const _pollEvery = Duration(seconds: 8);
  static const _maxVideoSlide = Duration(seconds: 35);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pollTimer?.cancel();
    _mediaSub?.cancel();
    _notesSub?.cancel();
    _focusNode.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _next() => _advance(manual: true);

  void _prev() {
    if (_queue.isEmpty) return;
    setState(() {
      _index = (_index - 1 + _queue.length) % _queue.length;
      _slideStartedAt = DateTime.now();
    });
    _scheduleCurrent();
  }

  int get _intervalSeconds {
    final s = _settings?.intervalSeconds ?? 5;
    return s <= 0 ? 5 : s;
  }

  bool _isVideo(_SlideContent item) =>
      item.kind == _SlideKind.media && item.media!.type == 'video';

  /// Goes to the next slide. Newly uploaded items jump the line.
  void _advance({bool manual = false}) {
    if (!mounted || _queue.isEmpty) return;

    setState(() {
      String? freshId;
      while (_fresh.isNotEmpty && freshId == null) {
        final id = _fresh.removeAt(0);
        if (_queue.any((q) => q.id == id)) freshId = id;
      }

      if (freshId != null && !manual) {
        _index = _queue.indexWhere((q) => q.id == freshId);
        _freshShown.add(freshId);
      } else {
        _index = (_index + 1) % _queue.length;
      }
      _slideStartedAt = DateTime.now();
    });
    _scheduleCurrent();
  }

  /// One timer per slide: photos/notes use the interval, videos play to the
  /// end (the video widget calls [_advance]) with a safety limit.
  void _scheduleCurrent() {
    _timer?.cancel();
    if (_queue.isEmpty) return;
    final current = _queue[_index.clamp(0, _queue.length - 1)];
    final wait = _isVideo(current)
        ? _maxVideoSlide
        : Duration(seconds: _intervalSeconds);
    _timer = Timer(wait, _advance);
  }

  /// New content arrived: show it right away unless the current slide just
  /// started (min 2s) or a video is playing.
  void _onFreshArrived() {
    if (_queue.isEmpty) return;
    final current = _queue[_index.clamp(0, _queue.length - 1)];
    if (_isVideo(current)) return;
    final shown = DateTime.now().difference(_slideStartedAt);
    const minShow = Duration(seconds: 2);
    _timer?.cancel();
    _timer = Timer(shown >= minShow ? Duration.zero : minShow - shown, _advance);
  }

  void _exitSlideshow() {
    final slug = _album?.slug ?? widget.slug;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }

    final next = (widget.nextLocation ?? '').trim();
    if (next.isNotEmpty && next.startsWith('/')) {
      context.go(next);
      return;
    }

    final user = supabase.auth.currentUser;
    final isOwnerSession = (user?.email ?? '').trim().isNotEmpty;
    context.go(isOwnerSession ? '/' : '/a/$slug');
  }

  Future<void> _load() async {
    try {
      final album = await _service.getAlbumBySlug(widget.slug);
      final settings =
          await _slideshowSettingsService.get(album.id) ??
          SlideshowSettings.defaults(album.id);

      final requiresCode =
          album.guestAccessCodeEnabled || album.visibility == 'code_protected';

      bool granted = true;
      if (requiresCode) {
        await _guestSessionService.ensureSignedIn();
        granted = await _uploadService.hasAlbumAccess(albumId: album.id);
      }

      if (!mounted) return;
      setState(() {
        _album = album;
        _settings = settings;
        _accessGranted = granted;
      });

      if (!granted) return;

      _startSlideshow(album: album, settings: settings);
    } catch (e) {
      setState(() => _error = e);
    }
  }

  void _startSlideshow({
    required Album album,
    required SlideshowSettings settings,
  }) {
    _timer?.cancel();
    _pollTimer?.cancel();
    _mediaSub?.cancel();
    _notesSub?.cancel();
    _mediaById.clear();
    _notesById.clear();
    _queue.clear();
    _fresh.clear();
    _freshShown.clear();
    _mediaPrimed = false;
    _notesPrimed = !settings.showNotes;
    _index = 0;

    _subscribeLive(album, settings);

    // Safety net: even if Realtime is unavailable (network, publication,
    // sleeping tab), new uploads appear within a few seconds.
    _pollTimer = Timer.periodic(_pollEvery, (_) => _poll(album, settings));
    _poll(album, settings);
  }

  bool _mediaVisible(MediaUpload m, SlideshowSettings settings) {
    if (settings.onlyApprovedMedia && m.status.toLowerCase() != 'approved') {
      return false;
    }
    if (m.isHidden) return false;
    if (settings.onlyFeaturedMedia && !m.isFeatured) return false;
    if (m.type == 'photo') return settings.showPhotos;
    if (m.type == 'video') return settings.showVideos;
    // Audio has no picture: keep it out of the visual display.
    return false;
  }

  bool _noteVisible(MemoryNote n, SlideshowSettings settings) {
    if (settings.onlyApprovedMedia && n.status.toLowerCase() != 'approved') {
      return false;
    }
    if (n.isHidden) return false;
    if (settings.onlyFeaturedMedia && !n.isFeatured) return false;
    return true;
  }

  void _subscribeLive(Album album, SlideshowSettings settings) {
    _mediaSub?.cancel();
    _notesSub?.cancel();

    _mediaSub = supabase
        .from('media_uploads')
        .stream(primaryKey: ['id'])
        .eq('album_id', album.id)
        .order('created_at', ascending: true)
        .listen(
          (rows) {
            final media = rows
                .map((e) => MediaUpload.fromJson(e))
                .where((m) => _mediaVisible(m, settings))
                .toList();
            if (!mounted) return;
            _live = true;
            _applyMediaSnapshot(media);
          },
          onError: (_) {
            // Polling keeps the display up to date; retry the live channel.
            if (mounted) setState(() => _live = false);
            Future.delayed(const Duration(seconds: 10), () {
              if (mounted && _album?.id == album.id) {
                _subscribeLive(album, settings);
              }
            });
          },
        );

    if (settings.showNotes) {
      _notesSub = supabase
          .from('notes')
          .stream(primaryKey: ['id'])
          .eq('album_id', album.id)
          .order('created_at', ascending: true)
          .listen(
            (rows) {
              final notes = rows
                  .map((e) => MemoryNote.fromJson(e))
                  .where((n) => _noteVisible(n, settings))
                  .toList();
              if (!mounted) return;
              _applyNotesSnapshot(notes);
            },
            onError: (_) {},
          );
    }
  }

  Future<void> _poll(Album album, SlideshowSettings settings) async {
    try {
      final mediaRows = await supabase
          .from('media_uploads')
          .select()
          .eq('album_id', album.id)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: true);
      if (!mounted) return;
      _applyMediaSnapshot(
        (mediaRows as List)
            .map((e) => MediaUpload.fromJson(e as Map<String, dynamic>))
            .where((m) => _mediaVisible(m, settings))
            .toList(),
      );

      if (settings.showNotes) {
        final noteRows = await supabase
            .from('notes')
            .select()
            .eq('album_id', album.id)
            .isFilter('deleted_at', null)
            .order('created_at', ascending: true);
        if (!mounted) return;
        _applyNotesSnapshot(
          (noteRows as List)
              .map((e) => MemoryNote.fromJson(e as Map<String, dynamic>))
              .where((n) => _noteVisible(n, settings))
              .toList(),
        );
      }
    } catch (_) {
      // Temporary network error: next poll retries.
    }
  }

  Future<void> _unlock(Album album) async {
    if (_unlocking) return;
    final code = _codeCtrl.text.trim();
    if (code.length < 4) return;

    setState(() => _unlocking = true);
    try {
      await _guestSessionService.ensureSignedIn();
      final ok = await _uploadService.verifyAccessCode(
        albumId: album.id,
        code: code,
      );
      if (!ok) throw Exception('Incorrect access code.');

      if (!mounted) return;
      setState(() => _accessGranted = true);

      final settings = _settings ?? SlideshowSettings.defaults(album.id);
      _startSlideshow(album: album, settings: settings);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _unlocking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: ErrorView(
          message: safeUserErrorMessage(
            _error,
            fallback: 'We could not load this slideshow. Please try again.',
          ),
        ),
      );
    }
    if (_album == null) {
      return const Scaffold(body: LoadingView(message: 'Loading slideshow...'));
    }

    final album = _album!;
    final settings = _settings ?? SlideshowSettings.defaults(album.id);
    final requiresCode =
        album.guestAccessCodeEnabled || album.visibility == 'code_protected';

    if (requiresCode && !_accessGranted) {
      final hint = (album.guestAccessCodeHint ?? '').trim();
      return Scaffold(
        backgroundColor: (settings.backgroundColor).toColorOr(Colors.black),
        body: Center(
          child: SaasSurface(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LogoMark(size: 56),
                const SizedBox(height: 14),
                const Text(
                  'Protected slideshow',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(
                  hint.isEmpty
                      ? 'Enter the access code to start the slideshow.'
                      : hint,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _codeCtrl,
                  enabled: !_unlocking,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (!_unlocking) _unlock(album);
                  },
                  decoration: const InputDecoration(labelText: 'Access code'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: _unlocking ? null : () => _unlock(album),
                    child: Text(_unlocking ? 'Verifying...' : 'Enter'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final items = _queue;
    final safeIndex = items.isEmpty ? 0 : (_index >= items.length ? 0 : _index);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    final hudPad = compact ? 16.0 : 34.0;

    return Scaffold(
      backgroundColor: (settings.backgroundColor).toColorOr(Colors.black),
      body: !settings.enabled
          ? Center(
              child: SaasSurface(
                constraints: const BoxConstraints(maxWidth: 540),
                child: const Text('Slideshow is disabled for this album.'),
              ),
            )
          : items.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LogoMark(size: compact ? 56 : 72),
                  SizedBox(height: compact ? 16 : 22),
                  Icon(
                    iconForEventType(album.eventType),
                    size: compact ? 30 : 34,
                    color: (album.themeColor)
                        .toColorOr(Colors.white)
                        .mix(Colors.white, 0.25),
                  ),
                  SizedBox(height: compact ? 10 : 12),
                  Text(
                    'Waiting for memories...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 28 : 34,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _focusNode.requestFocus(),
                  child: Focus(
                    focusNode: _focusNode,
                    autofocus: true,
                    onKeyEvent: (_, event) {
                      if (event is! KeyDownEvent) return KeyEventResult.ignored;
                      if (items.isEmpty) return KeyEventResult.ignored;

                      if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                        _next();
                        return KeyEventResult.handled;
                      }
                      if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                        _prev();
                        return KeyEventResult.handled;
                      }
                      if (event.logicalKey == LogicalKeyboardKey.escape) {
                        _exitSlideshow();
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 850),
                  transitionBuilder: (child, animation) {
                    if (settings.transitionStyle.toLowerCase() == 'slide') {
                      final offsetAnimation =
                          Tween<Offset>(
                            begin: const Offset(0.06, 0),
                            end: Offset.zero,
                          ).animate(
                            CurvedAnimation(
                              parent: animation,
                              curve: Curves.easeOut,
                            ),
                          );
                      return SlideTransition(
                        position: offsetAnimation,
                        child: child,
                      );
                    }
                    return FadeTransition(opacity: animation, child: child);
                  },
                  child: _SlideItem(
                    key: ValueKey(items[safeIndex].key),
                    item: items[safeIndex],
                    textColor: (settings.textColor).toColorOr(Colors.white),
                    showCaptions: settings.showCaptions,
                    muted: _muted,
                    onVideoEnded: () {
                      if (!mounted || _queue.isEmpty) return;
                      final current = _queue[_index.clamp(0, _queue.length - 1)];
                      if (current.id == items[safeIndex].id) _advance();
                    },
                  ),
                ),
                if (_freshShown.contains(items[safeIndex].id))
                  Positioned(
                    top: hudPad,
                    left: hudPad,
                    child: _NewBadge(key: ValueKey('new-${items[safeIndex].id}')),
                  ),
                Positioned(
                  top: hudPad,
                  right: hudPad,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(.35),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white.withOpacity(.12)),
                    ),
                    child: IconButton(
                      tooltip: 'Salir del slideshow',
                      onPressed: _exitSlideshow,
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.white,
                    ),
                  ),
                ),
                Positioned(
                  left: hudPad,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.28),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withOpacity(.12),
                        ),
                      ),
                      child: IconButton(
                        tooltip: 'Anterior',
                        onPressed: _prev,
                        icon: const Icon(Icons.chevron_left_rounded),
                        iconSize: compact ? 42 : 54,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: hudPad,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.28),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withOpacity(.12),
                        ),
                      ),
                      child: IconButton(
                        tooltip: 'Siguiente',
                        onPressed: _next,
                        icon: const Icon(Icons.chevron_right_rounded),
                        iconSize: compact ? 42 : 54,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: hudPad,
                  right: hudPad,
                  bottom: hudPad,
                  child: Container(
                    padding: EdgeInsets.all(compact ? 16 : 20),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(.45),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(.14)),
                    ),
                    child: Row(
                      children: [
                        LogoMark(size: compact ? 38 : 44),
                        SizedBox(width: compact ? 12 : 16),
                        Expanded(
                          child: Text(
                            album.title,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: compact ? 22 : 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                        _LiveDot(live: _live),
                        const SizedBox(width: 12),
                        if (_isVideo(items[safeIndex])) ...[
                          IconButton(
                            tooltip: _muted ? 'Activar sonido' : 'Silenciar',
                            onPressed: () => setState(() => _muted = !_muted),
                            icon: Icon(
                              _muted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                            ),
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          '${safeIndex + 1}/${items.length}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  void _applyMediaSnapshot(List<MediaUpload> media) {
    final incoming = {for (final m in media) m.id: m};
    final added = media.where((m) => !_mediaById.containsKey(m.id)).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    _mediaById
      ..removeWhere((id, _) => !incoming.containsKey(id))
      ..addAll(incoming);

    final fresh = _mediaPrimed ? added.map((m) => m.id).toList() : <String>[];
    _mediaPrimed = true;
    _afterSnapshot(fresh);
  }

  void _applyNotesSnapshot(List<MemoryNote> notes) {
    final incoming = {for (final n in notes) n.id: n};
    final added = notes.where((n) => !_notesById.containsKey(n.id)).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    _notesById
      ..removeWhere((id, _) => !incoming.containsKey(id))
      ..addAll(incoming);

    final fresh = _notesPrimed ? added.map((n) => n.id).toList() : <String>[];
    _notesPrimed = true;
    _afterSnapshot(fresh);
  }

  void _afterSnapshot(List<String> freshIds) {
    final wasEmpty = _queue.isEmpty;
    setState(() {
      _reconcileQueue();
      for (final id in freshIds) {
        if (!_fresh.contains(id)) _fresh.add(id);
      }
    });

    if (_queue.isEmpty) {
      _timer?.cancel();
      return;
    }
    if (wasEmpty) {
      // First content (or first upload on an empty album): start playing.
      _slideStartedAt = DateTime.now();
      if (freshIds.isNotEmpty) {
        _advance();
      } else {
        _scheduleCurrent();
      }
      return;
    }
    if (freshIds.isNotEmpty) _onFreshArrived();
  }

  void _reconcileQueue() {
    final allowedIds = <String>{..._mediaById.keys, ..._notesById.keys};
    final currentId = _queue.isEmpty
        ? null
        : _queue[_index.clamp(0, _queue.length - 1)].id;

    // Refresh items whose data changed (caption, status...).
    for (var i = 0; i < _queue.length; i++) {
      final item = _queue[i];
      if (item.kind == _SlideKind.media && _mediaById[item.id] != null) {
        _queue[i] = _SlideContent.media(_mediaById[item.id]!);
      } else if (item.kind == _SlideKind.note && _notesById[item.id] != null) {
        _queue[i] = _SlideContent.note(_notesById[item.id]!);
      }
    }

    // Remove items that no longer exist / no longer match filters.
    _queue.removeWhere((item) => !allowedIds.contains(item.id));
    _fresh.removeWhere((id) => !allowedIds.contains(id));

    // Keep showing the same slide when others are added or removed.
    if (currentId != null) {
      final kept = _queue.indexWhere((q) => q.id == currentId);
      if (kept >= 0) _index = kept;
    }

    final queuedIds = _queue.map((e) => e.id).toSet();

    // Append new items at the end (real-time without re-sorting).
    final newItems = <_SlideContent>[
      for (final m in _mediaById.values)
        if (!queuedIds.contains(m.id)) _SlideContent.media(m),
      for (final n in _notesById.values)
        if (!queuedIds.contains(n.id)) _SlideContent.note(n),
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    _queue.addAll(newItems);

    if (_queue.isEmpty) {
      _index = 0;
    } else if (_index >= _queue.length) {
      _index = 0;
    }
  }
}

class _SlideItem extends StatelessWidget {
  const _SlideItem({
    super.key,
    required this.item,
    required this.textColor,
    required this.showCaptions,
    required this.muted,
    required this.onVideoEnded,
  });

  final _SlideContent item;
  final Color textColor;
  final bool showCaptions;
  final bool muted;

  /// Called when a video finishes, or when a file cannot be loaded (skip).
  final VoidCallback onVideoEnded;

  @override
  Widget build(BuildContext context) {
    if (item.kind == _SlideKind.note) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 880),
          padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(.32),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(.14)),
          ),
          child: Text(
            item.note!.message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontSize: 34,
              height: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
    }

    final media = item.media!;

    if (media.type == 'photo') {
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: media.fileUrl,
            fit: BoxFit.contain,
            placeholder: (_, __) =>
                const Center(child: CircularProgressIndicator()),
            errorWidget: (_, __, ___) => _BrokenSlide(onSkip: onVideoEnded),
          ),
          if (showCaptions && (media.caption ?? '').trim().isNotEmpty)
            _Caption(text: media.caption!.trim(), color: textColor),
        ],
      );
    }

    if (media.type == 'video') {
      return Stack(
        fit: StackFit.expand,
        children: [
          _VideoSlide(
            url: media.fileUrl,
            muted: muted,
            onEnded: onVideoEnded,
          ),
          if (showCaptions && (media.caption ?? '').trim().isNotEmpty)
            _Caption(text: media.caption!.trim(), color: textColor),
        ],
      );
    }

    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(.12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              media.type == 'video'
                  ? Icons.play_circle_fill_rounded
                  : Icons.audiotrack_rounded,
              color: textColor,
              size: 100,
            ),
            const SizedBox(height: 18),
            Text(
              media.type == 'video' ? 'Video recibido' : 'Audio recibido',
              style: TextStyle(
                color: textColor,
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (showCaptions && (media.caption ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                media.caption!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor.withOpacity(0.85),
                  fontSize: 16,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _SlideKind { media, note }

class _SlideContent {
  const _SlideContent._({required this.kind, this.media, this.note});

  final _SlideKind kind;
  final MediaUpload? media;
  final MemoryNote? note;

  String get key => kind == _SlideKind.media ? media!.id : note!.id;
  String get id => key;

  DateTime get createdAt =>
      kind == _SlideKind.media ? media!.createdAt : note!.createdAt;

  factory _SlideContent.media(MediaUpload media) =>
      _SlideContent._(kind: _SlideKind.media, media: media);

  factory _SlideContent.note(MemoryNote note) =>
      _SlideContent._(kind: _SlideKind.note, note: note);
}

/// Plays a video once (autoplay), then calls [onEnded]. Browsers only allow
/// autoplay without sound, so it starts muted; the HUD toggles sound.
class _VideoSlide extends StatefulWidget {
  const _VideoSlide({
    required this.url,
    required this.muted,
    required this.onEnded,
  });

  final String url;
  final bool muted;
  final VoidCallback onEnded;

  @override
  State<_VideoSlide> createState() => _VideoSlideState();
}

class _VideoSlideState extends State<_VideoSlide> {
  late final VideoPlayerController _controller =
      VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool _ready = false;
  bool _failed = false;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTick);
    _init();
  }

  Future<void> _init() async {
    try {
      await _controller.initialize();
      await _controller.setLooping(false);
      await _controller.setVolume(widget.muted ? 0 : 1);
      if (!mounted) return;
      setState(() => _ready = true);
      await _controller.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  void _onTick() {
    final v = _controller.value;
    if (v.hasError && !_failed) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (_ended || !v.isInitialized || v.duration == Duration.zero) return;
    final done =
        !v.isPlaying &&
        v.position >= v.duration - const Duration(milliseconds: 250);
    if (done) {
      _ended = true;
      widget.onEnded();
    }
  }

  @override
  void didUpdateWidget(covariant _VideoSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.muted != widget.muted && _ready) {
      _controller.setVolume(widget.muted ? 0 : 1);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return _BrokenSlide(onSkip: widget.onEnded);
    if (!_ready) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: _controller.value.aspectRatio == 0
            ? 16 / 9
            : _controller.value.aspectRatio,
        child: VideoPlayer(_controller),
      ),
    );
  }
}

/// A file that cannot be loaded: show briefly, then move on.
class _BrokenSlide extends StatefulWidget {
  const _BrokenSlide({required this.onSkip});

  final VoidCallback onSkip;

  @override
  State<_BrokenSlide> createState() => _BrokenSlideState();
}

class _BrokenSlideState extends State<_BrokenSlide> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1200), widget.onSkip);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: Colors.white24,
        size: 64,
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 140,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 760),
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(.45),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// "NEW" tag for content uploaded while the display is open.
class _NewBadge extends StatelessWidget {
  const _NewBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(
        scale: t,
        alignment: Alignment.topLeft,
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF77CC3E),
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 16)],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
            SizedBox(width: 6),
            Text(
              '¡NUEVO!',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pulsing indicator: green when the live channel is connected.
class _LiveDot extends StatefulWidget {
  const _LiveDot({required this.live});

  final bool live;

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.live
        ? const Color(0xFF5EC47E)
        : const Color(0xFFE08832);
    return Tooltip(
      message: widget.live
          ? 'En vivo: lo nuevo aparece al instante'
          : 'Reconectando: revisando cada pocos segundos',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'EN VIVO',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}
