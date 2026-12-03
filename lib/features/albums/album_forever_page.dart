import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/app_config.dart';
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

/// Subscription features for one album.
class AlbumForeverPage extends StatelessWidget {
  const AlbumForeverPage({super.key, required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context) {
    return AppShell(
      current: ShellSection.albums,
      child: SubscriptionGate(
        feature: 'Custom URL, family invitations and anniversary emails',
        emoji: '👨‍👩‍👧',
        child: _ForeverBody(albumId: albumId),
      ),
    );
  }
}

class _ForeverData {
  _ForeverData(this.album, this.members, this.collections);

  Album album;
  List<FamilyMember> members;
  final List<AlbumCollection> collections;
}

class _ForeverBody extends StatefulWidget {
  const _ForeverBody({required this.albumId});

  final String albumId;

  @override
  State<_ForeverBody> createState() => _ForeverBodyState();
}

class _ForeverBodyState extends State<_ForeverBody> {
  final _albums = AlbumService();
  final _memories = MemoriesService();
  late Future<_ForeverData> _future = _load();

  Future<_ForeverData> _load() async {
    final results = await Future.wait([
      _albums.getAlbumById(widget.albumId),
      _memories.familyMembers(widget.albumId),
      _memories.collections(),
    ]);
    return _ForeverData(
      results[0] as Album,
      results[1] as List<FamilyMember>,
      results[2] as List<AlbumCollection>,
    );
  }

  void _toastError(Object e) {
    if (!mounted) return;
    context.showTopRightSnackBar(
      subscriptionErrorMessage(e) ??
          safeUserErrorMessage(e, fallback: 'Something went wrong. Try again.'),
      type: ToastType.error,
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    context.showTopRightSnackBar(message, type: ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: FvColors.bg,
      child: FutureBuilder<_ForeverData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
          }
          if (snap.hasError) {
            return ErrorView(
              message: safeUserErrorMessage(
                snap.error,
                fallback: 'We could not load this album.',
              ),
              onRetry: () => setState(() => _future = _load()),
            );
          }
          final data = snap.data!;
          final album = data.album;

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 980;
              final pad = wide ? 48.0 : 20.0;

              final left = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FvReveal(
                    delay: 120,
                    child: _CustomUrlCard(
                      album: album,
                      onSaved: (updated) {
                        setState(() => data.album = updated);
                        _toast('Your new album URL is live. Old links still work.');
                      },
                      onError: _toastError,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FvReveal(
                    delay: 200,
                    child: _AnniversaryCard(
                      album: album,
                      onChanged: (enabled) async {
                        try {
                          await _memories.setAnniversaryEmails(album.id, enabled);
                          final updated = await _albums.getAlbumById(album.id);
                          setState(() => data.album = updated);
                        } catch (e) {
                          _toastError(e);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  FvReveal(
                    delay: 260,
                    child: _CollectionAndShowCard(
                      album: album,
                      collections: data.collections,
                      onCollection: (id) async {
                        try {
                          await _memories.moveAlbumToCollection(album.id, id);
                          final updated = await _albums.getAlbumById(album.id);
                          setState(() => data.album = updated);
                          _toast('Collection updated.');
                        } catch (e) {
                          _toastError(e);
                        }
                      },
                    ),
                  ),
                ],
              );

              final right = FvReveal(
                delay: 160,
                child: _FamilyCard(
                  album: album,
                  members: data.members,
                  onChanged: () async {
                    final members = await _memories.familyMembers(album.id);
                    setState(() => data.members = members);
                  },
                  onError: _toastError,
                  onToast: _toast,
                ),
              );

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(pad, 24, pad, 56),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1240),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => context.go('/album/${album.id}'),
                            icon: const Icon(Icons.arrow_back_rounded, size: 18),
                            label: Text(
                              'Back to album',
                              style: fvFont(size: 15, weight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const FvReveal(child: FvEyebrow('Forever')),
                        const SizedBox(height: 20),
                        FvReveal(
                          delay: 60,
                          child: FvTitle(
                            '${(album.themeEmoji ?? '').isNotEmpty ? '${album.themeEmoji} ' : ''}${album.title}',
                            wide: wide,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FvReveal(
                          delay: 90,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                color: FvColors.blue,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Available forever while your subscription is active. '
                                  'Guests and family can keep adding memories.',
                                  style: fvFont(size: 16.5, color: FvColors.muted),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: left),
                              const SizedBox(width: 20),
                              Expanded(child: right),
                            ],
                          )
                        else ...[
                          left,
                          const SizedBox(height: 18),
                          right,
                        ],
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

// ------------------------------------------------------------- custom URL

class _CustomUrlCard extends StatefulWidget {
  const _CustomUrlCard({
    required this.album,
    required this.onSaved,
    required this.onError,
  });

  final Album album;
  final ValueChanged<Album> onSaved;
  final ValueChanged<Object> onError;

  @override
  State<_CustomUrlCard> createState() => _CustomUrlCardState();
}

enum _SlugState { unchanged, invalid, checking, available, taken }

class _CustomUrlCardState extends State<_CustomUrlCard> {
  final _memories = MemoriesService();
  late final _ctrl = TextEditingController(text: widget.album.slug);
  Timer? _debounce;
  _SlugState _state = _SlugState.unchanged;
  bool _saving = false;

  @override
  void didUpdateWidget(covariant _CustomUrlCard old) {
    super.didUpdateWidget(old);
    if (old.album.slug != widget.album.slug) {
      _ctrl.text = widget.album.slug;
      _state = _SlugState.unchanged;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    final slug = MemoriesService.normalizeSlug(raw);
    _debounce?.cancel();
    if (slug == widget.album.slug) {
      setState(() => _state = _SlugState.unchanged);
      return;
    }
    if (!MemoriesService.slugPattern.hasMatch(slug)) {
      setState(() => _state = _SlugState.invalid);
      return;
    }
    setState(() => _state = _SlugState.checking);
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      try {
        final ok = await _memories.isSlugAvailable(slug, albumId: widget.album.id);
        if (!mounted || MemoriesService.normalizeSlug(_ctrl.text) != slug) return;
        setState(() => _state = ok ? _SlugState.available : _SlugState.taken);
      } catch (_) {
        if (mounted) setState(() => _state = _SlugState.taken);
      }
    });
  }

  Future<void> _save() async {
    final slug = MemoriesService.normalizeSlug(_ctrl.text);
    setState(() => _saving = true);
    try {
      final updated = await _memories.updateSlug(widget.album.id, slug);
      widget.onSaved(updated);
    } catch (e) {
      widget.onError(e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (String hint, Color color, IconData icon) = switch (_state) {
      _SlugState.unchanged => ('This is your current URL.', FvColors.muted, Icons.link_rounded),
      _SlugState.invalid => (
        'Use 3-60 lowercase letters, numbers or dashes.',
        FvColors.orange,
        Icons.error_outline_rounded,
      ),
      _SlugState.checking => ('Checking...', FvColors.muted, Icons.more_horiz_rounded),
      _SlugState.available => ('Available!', const Color(0xFF2E9D57), Icons.check_circle_rounded),
      _SlugState.taken => ('Already taken. Try another one.', FvColors.orange, Icons.cancel_outlined),
    };
    final url = '${AppConfig.appPublicBaseUrl}/a/${widget.album.slug}';

    return _Panel(
      emoji: '🔗',
      title: 'Custom gallery URL',
      subtitle: 'Old links and printed QR codes keep working after you change it.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _ctrl,
            onChanged: _onChanged,
            enabled: !_saving,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9 -]')),
              LengthLimitingTextInputFormatter(60),
            ],
            style: fvFont(size: 16, weight: FontWeight.w600),
            decoration: InputDecoration(
              prefixText: '${Uri.parse(AppConfig.appPublicBaseUrl).host}/a/',
              prefixStyle: fvFont(size: 16, color: FvColors.muted),
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Row(
              key: ValueKey(_state),
              children: [
                Icon(icon, size: 17, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(hint, style: fvFont(size: 14, color: color)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FvSolidButton(
                  label: 'Save URL',
                  loading: _saving,
                  onTap: _state == _SlugState.available ? _save : null,
                ),
              ),
              const SizedBox(width: 10),
              IconButton.outlined(
                tooltip: 'Copy current link',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (context.mounted) {
                    context.showTopRightSnackBar('Link copied.', type: ToastType.success);
                  }
                },
                icon: const Icon(Icons.copy_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- anniversary

class _AnniversaryCard extends StatelessWidget {
  const _AnniversaryCard({required this.album, required this.onChanged});

  final Album album;
  final ValueChanged<bool> onChanged;

  DateTime? _nextAnniversary() {
    final d = album.eventDate;
    if (d == null) return null;
    final now = DateTime.now();
    var next = DateTime(now.year, d.month, d.day);
    if (!next.isAfter(DateTime(now.year, now.month, now.day))) {
      next = DateTime(now.year + 1, d.month, d.day);
    }
    if (next.year <= d.year) next = DateTime(d.year + 1, d.month, d.day);
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final next = _nextAnniversary();
    return _Panel(
      emoji: '🎂',
      title: 'Anniversary emails',
      subtitle: next == null
          ? 'Add an event date in the album settings to get yearly memory emails.'
          : 'Next one: ${DateFormat.yMMMMd().format(next)}. Sent to you and every invited family member.',
      trailing: Switch.adaptive(
        value: album.anniversaryEmailsEnabled && album.eventDate != null,
        activeColor: FvColors.green,
        onChanged: album.eventDate == null ? null : onChanged,
      ),
    );
  }
}

// ---------------------------------------------------- collection + show

class _CollectionAndShowCard extends StatelessWidget {
  const _CollectionAndShowCard({
    required this.album,
    required this.collections,
    required this.onCollection,
  });

  final Album album;
  final List<AlbumCollection> collections;
  final ValueChanged<String?> onCollection;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      emoji: '🗂️',
      title: 'Family collection & presentation',
      subtitle: 'Organize this album and play it full screen.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String?>(
            value: collections.any((c) => c.id == album.collectionId)
                ? album.collectionId
                : null,
            decoration: const InputDecoration(labelText: 'Collection'),
            items: [
              const DropdownMenuItem(value: null, child: Text('No collection')),
              for (final c in collections)
                DropdownMenuItem(
                  value: c.id,
                  child: Text('${c.emoji ?? '🗂️'} ${c.name}'),
                ),
            ],
            onChanged: onCollection,
          ),
          if (collections.isEmpty) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.go('/memories?tab=collections'),
              child: const Text('Create your first collection'),
            ),
          ],
          const SizedBox(height: 14),
          FvOutlineButton(
            label: 'Play presentation',
            icon: Icons.play_arrow_rounded,
            dense: true,
            onTap: () => context.push('/memories/presentation?album=${album.id}'),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ family

class _FamilyCard extends StatefulWidget {
  const _FamilyCard({
    required this.album,
    required this.members,
    required this.onChanged,
    required this.onError,
    required this.onToast,
  });

  final Album album;
  final List<FamilyMember> members;
  final Future<void> Function() onChanged;
  final ValueChanged<Object> onError;
  final ValueChanged<String> onToast;

  @override
  State<_FamilyCard> createState() => _FamilyCardState();
}

class _FamilyCardState extends State<_FamilyCard> {
  static final _emailRegex = RegExp(
    r'^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$',
    caseSensitive: false,
  );

  final _memories = MemoriesService();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _relation = TextEditingController();
  bool _busy = false;
  String? _busyId;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _relation.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    final email = _email.text.trim();
    if (!_emailRegex.hasMatch(email)) {
      widget.onError(Exception('Please enter a valid email.'));
      return;
    }
    setState(() => _busy = true);
    try {
      final sent = await _memories.inviteFamilyMember(
        albumId: widget.album.id,
        email: email,
        name: _name.text,
        relationship: _relation.text,
      );
      _name.clear();
      _email.clear();
      _relation.clear();
      await widget.onChanged();
      widget.onToast(
        sent
            ? 'Invitation sent to $email.'
            : 'Saved. We could not send the email yet, try "Resend".',
      );
    } catch (e) {
      widget.onError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend(FamilyMember m) async {
    setState(() => _busyId = m.id);
    final ok = await _memories.resendInvite(m.id);
    await widget.onChanged();
    if (mounted) setState(() => _busyId = null);
    if (ok) {
      widget.onToast('Invitation sent again to ${m.email}.');
    } else {
      widget.onError(Exception('We could not send the email. Please try later.'));
    }
  }

  Future<void> _remove(FamilyMember m) async {
    setState(() => _busyId = m.id);
    try {
      await _memories.removeFamilyMember(m.id);
      await widget.onChanged();
    } catch (e) {
      widget.onError(e);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Panel(
      emoji: '👨‍👩‍👧',
      title: 'Permanent family invitations',
      subtitle: 'They get the album link by email and can view and add memories '
          'for as long as the album exists.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _name,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _relation,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Relationship',
                    hintText: 'Grandma, cousin...',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            onSubmitted: (_) => _invite(),
            decoration: const InputDecoration(labelText: 'Email *'),
          ),
          const SizedBox(height: 14),
          FvSolidButton(
            label: 'Send invitation',
            loading: _busy,
            background: FvColors.blue,
            onTap: _invite,
          ),
          const SizedBox(height: 18),
          if (widget.members.isEmpty)
            Text(
              'No family members yet.',
              style: fvFont(size: 14.5, color: FvColors.muted),
            ),
          for (var i = 0; i < widget.members.length; i++)
            FvReveal(
              key: ValueKey(widget.members[i].id),
              delay: i * 50,
              offset: 8,
              child: _MemberRow(
                member: widget.members[i],
                color: FvColors.cards[i % FvColors.cards.length],
                busy: _busyId == widget.members[i].id,
                onResend: () => _resend(widget.members[i]),
                onRemove: () => _remove(widget.members[i]),
              ),
            ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatefulWidget {
  const _MemberRow({
    required this.member,
    required this.color,
    required this.busy,
    required this.onResend,
    required this.onRemove,
  });

  final FamilyMember member;
  final Color color;
  final bool busy;
  final VoidCallback onResend;
  final VoidCallback onRemove;

  @override
  State<_MemberRow> createState() => _MemberRowState();
}

class _MemberRowState extends State<_MemberRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.member;
    final status = m.lastInviteError != null && m.invitedAt == null
        ? 'Email not sent yet'
        : m.invitedAt == null
        ? 'Pending'
        : 'Invited ${DateFormat.yMMMd().format(m.invitedAt!.toLocal())}';

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _hover ? FvColors.soft : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _hover ? FvColors.ink : FvColors.line),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: widget.color,
              child: Text(
                m.displayName.characters.first.toUpperCase(),
                style: fvFont(size: 15, weight: FontWeight.w700, color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.relationship == null
                        ? m.displayName
                        : '${m.displayName} · ${m.relationship}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: fvFont(size: 15, weight: FontWeight.w700),
                  ),
                  Text(
                    '${m.email} · $status',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: fvFont(size: 13, color: FvColors.muted),
                  ),
                ],
              ),
            ),
            if (widget.busy)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else ...[
              IconButton(
                tooltip: 'Resend invitation',
                onPressed: widget.onResend,
                icon: const Icon(Icons.forward_to_inbox_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: widget.onRemove,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- panel

class _Panel extends StatelessWidget {
  const _Panel({
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.child,
    this.trailing,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final Widget? child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return FvHoverCard(
      color: Colors.white,
      borderColor: FvColors.line,
      radius: 22,
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedScale(
                  scale: hover ? 1.15 : 1,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutBack,
                  child: Text(emoji, style: const TextStyle(fontSize: 28)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: fvFont(size: 20, weight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: fvFont(size: 14.5, color: FvColors.muted, height: 1.4),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            if (child != null) ...[const SizedBox(height: 18), child!],
          ],
        ),
      ),
    );
  }
}
