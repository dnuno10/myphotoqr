import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/plans.dart';
import '../../models/album.dart';
import '../../services/album_service.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/ui/safe_user_messages.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import 'album_card.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _albumService = AlbumService();
  final _howItWorksKey = GlobalKey();
  late Future<List<Album>> _future;

  @override
  void initState() {
    super.initState();
    _future = _albumService.getMyAlbums();
  }

  void _scrollToHowItWorks() {
    final ctx = _howItWorksKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      current: ShellSection.dashboard,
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

          return FvPage(
            builder: (context, wide) {
              final large = MediaQuery.sizeOf(context).width >= 1280;
              return [
                const FvReveal(child: FvEyebrow('Welcome to MyPhotoQR 👋')),
                const SizedBox(height: 28),
                FvReveal(
                  delay: 80,
                  child: _Hero(
                    wide: wide,
                    hasAlbums: albums.isNotEmpty,
                    onCreate: () => context.go('/create'),
                    onWatch: _scrollToHowItWorks,
                  ),
                ),
                const SizedBox(height: 36),
                _StatsRow(albums: albums),
                const SizedBox(height: 56),
                if (albums.isNotEmpty) ...[
                  _RecentAlbums(albums: albums),
                  const SizedBox(height: 56),
                ],
                const FvReveal(delay: 200, child: FvEyebrow('Plans')),
                const SizedBox(height: 20),
                _twoColumn(
                  wide: large,
                  children: const [
                    FvReveal(delay: 240, child: _PromoCard()),
                    FvReveal(delay: 300, child: _WhyChoose()),
                  ],
                ),
                const SizedBox(height: 56),
                const FvReveal(delay: 200, child: FvEyebrow('Get started')),
                const SizedBox(height: 20),
                const FvReveal(delay: 240, child: _PopularEvents()),
                const SizedBox(height: 20),
                FvReveal(
                  delay: 300,
                  child: _HowItWorks(key: _howItWorksKey),
                ),
              ];
            },
          );
        },
      ),
    );
  }
}

Widget _twoColumn({required bool wide, required List<Widget> children}) {
  if (!wide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [children[0], const SizedBox(height: 18), children[1]],
    );
  }

  // No IntrinsicHeight: children use LayoutBuilder.
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: children[0]),
      const SizedBox(width: 18),
      Expanded(child: children[1]),
    ],
  );
}

// ---------------------------------------------------------------------------
// Hero

class _Hero extends StatelessWidget {
  const _Hero({
    required this.wide,
    required this.hasAlbums,
    required this.onCreate,
    required this.onWatch,
  });

  final bool wide;
  final bool hasAlbums;
  final VoidCallback onCreate;
  final VoidCallback onWatch;

  @override
  Widget build(BuildContext context) {
    final title = hasAlbums
        ? 'Manage every event from one place.'
        : 'Create your first QR album and start collecting memories.';

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: fvFont(
            size: wide ? 56 : 38,
            weight: FontWeight.w500,
            height: 1.12,
            letterSpacing: wide ? -1.6 : -1,
          ),
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Text(
            'Turn any event into a shared photo experience. Create your '
            'album, get a QR code, share it with your guests, and collect '
            'photos, videos and messages, all in one place.',
            style: fvFont(size: 18, color: FvColors.muted, height: 1.5),
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 220,
              child: FvSolidButton(label: 'Create album', onTap: onCreate),
            ),
            FvOutlineButton(
              label: 'How it works',
              icon: Icons.play_arrow_rounded,
              onTap: onWatch,
            ),
          ],
        ),
      ],
    );

    final image = _HeroImage(height: wide ? 380 : 220);

    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [copy, const SizedBox(height: 28), image],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 11, child: copy),
        const SizedBox(width: 36),
        Expanded(flex: 9, child: image),
      ],
    );
  }
}

class _HeroImage extends StatelessWidget {
  const _HeroImage({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return FvHoverCard(
      color: FvColors.soft,
      builder: (hover) => SizedBox(
        height: height,
        child: AnimatedScale(
          scale: hover ? 1.04 : 1,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          child: Image.asset(
            'assets/img/dashboard.png',
            fit: BoxFit.cover,
            width: double.infinity,
            alignment: Alignment.centerRight,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Metrics

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    final uploads = albums.fold<int>(0, (s, a) => s + a.totalUploads);
    final media = albums.fold<int>(
      0,
      (s, a) => s + a.totalPhotos + a.totalVideos,
    );
    final active = albums.where((a) => a.status == 'active').length;

    return FvGridRow(
      children: [
        FvMetricCard(
          label: 'Active albums',
          icon: Icons.photo_library_outlined,
          color: FvColors.blue,
          value: active.toDouble(),
          caption: active == 0 ? 'Create your first album' : 'Ready for guests',
          onTap: () => context.go('/albums'),
        ),
        FvMetricCard(
          label: 'Uploads',
          icon: Icons.cloud_upload_outlined,
          color: FvColors.green,
          value: uploads.toDouble(),
          caption: 'photos, videos and messages',
        ),
        FvMetricCard(
          label: 'Photos & videos',
          icon: Icons.perm_media_outlined,
          color: FvColors.orange,
          value: media.toDouble(),
          caption: 'your memories are safe',
        ),
        FvMetricCard(
          label: 'Plans from',
          icon: Icons.sell_outlined,
          color: FvColors.charcoal,
          value: Plans.basic.price,
          prefix: '\$',
          decimals: 2,
          caption: 'one-time payment per album',
          onTap: () => context.go('/pricing'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Recent albums

class _RecentAlbums extends StatelessWidget {
  const _RecentAlbums({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    final shown = albums.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FvReveal(
          delay: 180,
          child: Row(
            children: [
              const FvEyebrow('Your albums'),
              const Spacer(),
              FvLink(label: 'View all', onTap: () => context.go('/albums')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AlbumGrid(albums: shown),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Promo + features

class _PromoCard extends StatelessWidget {
  const _PromoCard();

  @override
  Widget build(BuildContext context) {
    const bullets = [
      'Full access to all features',
      'Cloud storage after your event',
      'Perfect for any occasion',
      'One-time payment',
    ];

    return FvHoverCard(
      color: FvColors.blue,
      onTap: () => context.go('/create'),
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Limited time offer',
                  style: fvFont(
                    size: 22,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '60% OFF',
                    style: fvFont(
                      size: 13,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Create a QR album for your next event.',
              style: fvFont(size: 16, color: Colors.white.withOpacity(0.78)),
            ),
            const SizedBox(height: 26),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      Plans.basic.priceLabel,
                      style: fvBigNumber().copyWith(height: 1),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '\$25',
                    style: fvFont(
                      size: 22,
                      color: Colors.white.withOpacity(0.6),
                    ).copyWith(decoration: TextDecoration.lineThrough),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Text(
                    'USD / album',
                    style: fvFont(
                      size: 15,
                      color: Colors.white.withOpacity(0.78),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'One-time payment. No hidden fees.',
              style: fvFont(size: 16, color: Colors.white.withOpacity(0.9)),
            ),
            const SizedBox(height: 22),
            for (final b in bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        b,
                        style: fvFont(size: 16, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            FvSolidButton(
              label: 'Create album now for ${Plans.basic.priceLabel}',
              hover: hover,
              background: Colors.white,
              foreground: FvColors.blue,
              onTap: () => context.go('/create'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WhyChoose extends StatelessWidget {
  const _WhyChoose();

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        Icons.qr_code_2_rounded,
        FvColors.blue,
        'QR code sharing',
        'Easy for guests to join',
      ),
      (
        Icons.shield_outlined,
        FvColors.green,
        'Moderation tools',
        'Approve, hide or auto-approve',
      ),
      (
        Icons.cloud_upload_outlined,
        FvColors.orange,
        'Guest uploads',
        'Photos, videos and messages',
      ),
      (
        Icons.download_rounded,
        FvColors.charcoal,
        'ZIP export',
        'Download all photos and videos',
      ),
      (
        Icons.slideshow_rounded,
        FvColors.indigo,
        'Live slideshow',
        'Updates in real time on any screen',
      ),
      (
        Icons.palette_outlined,
        FvColors.lime,
        'Customizable album',
        'Personalize with your own style',
      ),
      (
        Icons.lock_outline_rounded,
        FvColors.blue,
        'Privacy controls',
        'Keep your memories safe',
      ),
      (
        Icons.headset_mic_outlined,
        FvColors.green,
        'Email support',
        'Get help within 24–48 hours',
      ),
    ];

    return FvHoverCard(
      color: Colors.white,
      borderColor: FvColors.line,
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FvSectionHeader(
              title: 'Why choose MyPhotoQR?',
              subtitle:
                  'Everything you need for a seamless photo sharing '
                  'experience.',
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 460;
                final width = twoCols
                    ? (constraints.maxWidth - 18) / 2
                    : constraints.maxWidth;

                return Wrap(
                  spacing: 18,
                  runSpacing: 18,
                  children: [
                    for (var i = 0; i < items.length; i++)
                      SizedBox(
                        width: width,
                        child: FvReveal(
                          delay: 320 + i * 45,
                          offset: 8,
                          child: _FeatureRow(
                            icon: items[i].$1,
                            color: items[i].$2,
                            title: items[i].$3,
                            subtitle: items[i].$4,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatefulWidget {
  const _FeatureRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  State<_FeatureRow> createState() => _FeatureRowState();
}

class _FeatureRowState extends State<_FeatureRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Row(
        children: [
          AnimatedScale(
            scale: _hover ? 1.1 : 1,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: FvIconTile(icon: widget.icon, color: widget.color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: fvFont(size: 16, weight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.subtitle,
                  style: fvFont(size: 14, color: FvColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Event types + steps

class _PopularEvents extends StatelessWidget {
  const _PopularEvents();

  @override
  Widget build(BuildContext context) {
    const events = [
      ('wedding', 'Wedding', Icons.favorite_outline_rounded, FvColors.blue),
      ('birthday', 'Birthday', Icons.card_giftcard_rounded, FvColors.orange),
      (
        'baby_shower',
        'Baby Shower',
        Icons.child_friendly_outlined,
        FvColors.indigo,
      ),
      (
        'anniversary',
        'Anniversary',
        Icons.favorite_border_rounded,
        FvColors.green,
      ),
      ('graduation', 'Graduation', Icons.school_outlined, FvColors.charcoal),
      (
        'corporate',
        'Corporate',
        Icons.business_center_outlined,
        FvColors.lime,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FvSectionHeader(
          title: 'Popular event types',
          subtitle: 'Start with a template designed for your occasion.',
          action: FvLink(label: 'View all', onTap: () => context.go('/create')),
        ),
        const SizedBox(height: 20),
        FvGridRow(
          maxColumns: 6,
          minItemWidth: 150,
          baseDelay: 280,
          children: [
            for (final e in events)
              FvHoverCard(
                color: e.$4,
                radius: 22,
                onTap: () => context.go('/create?type=${e.$1}'),
                builder: (hover) => SizedBox(
                  height: 150,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedRotation(
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutBack,
                          turns: hover ? -0.06 : 0,
                          child: Icon(e.$3, color: Colors.white, size: 28),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: fvFont(
                                  size: 19,
                                  weight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 200),
                              opacity: hover ? 1 : 0,
                              child: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks({super.key});

  @override
  Widget build(BuildContext context) {
    const steps = [
      ('Create your album', 'Add event details and customize'),
      ('Get your QR code', 'Share it with your guests'),
      ('Collect memories', 'Guests upload photos, videos and messages'),
      ('Download & keep', 'Export everything anytime'),
    ];

    return FvHoverCard(
      color: Colors.white,
      borderColor: FvColors.line,
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FvSectionHeader(
              title: 'How it works',
              subtitle: 'Create. Share. Collect. Cherish.',
            ),
            const SizedBox(height: 24),
            FvGridRow(
              minItemWidth: 200,
              baseDelay: 340,
              children: [
                for (var i = 0; i < steps.length; i++)
                  _Step(
                    index: i + 1,
                    color: FvColors.cards[i % FvColors.cards.length],
                    title: steps[i].$1,
                    subtitle: steps[i].$2,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.index,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final int index;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: FvColors.soft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$index',
              style: fvFont(
                size: 17,
                weight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(title, style: fvFont(size: 17, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: fvFont(size: 14.5, color: FvColors.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}
