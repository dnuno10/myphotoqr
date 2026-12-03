import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/plans.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/widgets/app_shell.dart';

class PricingPage extends StatelessWidget {
  const PricingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      current: ShellSection.pricing,
      child: ColoredBox(
        color: FvColors.bg,
        child: LayoutBuilder(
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
                      const FvReveal(child: FvEyebrow('Pricing')),
                      const SizedBox(height: 28),
                      FvReveal(delay: 80, child: _Header(wide: wide)),
                      const SizedBox(height: 36),
                      const _StatRow(),
                      const SizedBox(height: 56),
                      const FvReveal(
                        delay: 200,
                        child: FvEyebrow('Choose your plan'),
                      ),
                      const SizedBox(height: 20),
                      _PlansGrid(wide: wide),
                      const SizedBox(height: 28),
                      const FvReveal(delay: 380, child: _ForeverCard()),
                      const SizedBox(height: 20),
                      const FvReveal(delay: 440, child: _VideoRuleStrip()),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header

class _Header extends StatelessWidget {
  const _Header({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Text(
            'Simple pricing for the memories that matter.',
            style: fvFont(
              size: wide ? 56 : 38,
              weight: FontWeight.w500,
              height: 1.12,
              letterSpacing: wide ? -1.6 : -1,
            ),
          ),
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Text(
            'Pay once per album. Your guests upload from a QR code or link, '
            'no app needed. Keep everything in the cloud for good with '
            '${SubscriptionPlan.name}.',
            style: fvFont(size: 18, color: FvColors.muted, height: 1.5),
          ),
        ),
      ],
    );

    final button = FvOutlineButton(
      label: 'Create an album',
      onTap: () => context.go('/create?plan=premium'),
    );

    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [text, const SizedBox(height: 22), button],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: text),
        const SizedBox(width: 24),
        Padding(padding: const EdgeInsets.only(bottom: 6), child: button),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Metric cards

class _Stat {
  const _Stat({
    required this.label,
    required this.icon,
    required this.color,
    required this.caption,
    this.value,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.text,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String caption;
  final double? value;
  final String prefix;
  final String suffix;
  final int decimals;
  final String? text;
}

class _StatRow extends StatelessWidget {
  const _StatRow();

  static final _stats = [
    _Stat(
      label: 'Basic',
      icon: Icons.cloud_outlined,
      color: FvColors.green,
      value: Plans.basic.retentionDays.toDouble(),
      suffix: ' days',
      caption: 'in the cloud after your event',
    ),
    _Stat(
      label: 'Premium',
      icon: Icons.diamond_outlined,
      color: FvColors.blue,
      value: Plans.premium.retentionDays.toDouble(),
      suffix: ' days',
      caption: 'in the cloud after your event',
    ),
    const _Stat(
      label: 'Videos',
      icon: Icons.videocam_outlined,
      color: FvColors.orange,
      value: Plans.maxVideoSeconds * 1.0,
      suffix: 's',
      caption: 'max per video. Everything else is unlimited',
    ),
    const _Stat(
      label: 'Premium',
      icon: Icons.all_inclusive_rounded,
      color: FvColors.charcoal,
      text: '∞',
      caption: 'uploads from all your guests',
    ),
    _Stat(
      label: 'Forever',
      icon: Icons.shield_outlined,
      color: FvColors.lime,
      value: SubscriptionPlan.monthly.price,
      prefix: '\$',
      decimals: 2,
      caption: 'a month. Your memories are never deleted',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 1100
            ? 5
            : c.maxWidth >= 720
            ? 3
            : c.maxWidth >= 460
            ? 2
            : 1;
        const gap = 18.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < _stats.length; i++)
              SizedBox(
                width: w,
                child: FvReveal(
                  delay: 140 + i * 90,
                  child: _StatCard(stat: _stats[i]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    final big = fvBigNumber();
    return FvHoverCard(
      color: stat.color,
      builder: (hover) => Container(
        height: 280,
        padding: const EdgeInsets.fromLTRB(26, 26, 26, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedRotation(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  turns: hover ? -0.06 : 0,
                  child: Icon(stat.icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 8),
                Text(
                  stat.label,
                  style: fvFont(
                    size: 22,
                    weight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: stat.text != null
                  ? Text(stat.text!, style: big)
                  : FvCountUp(
                      value: stat.value!,
                      prefix: stat.prefix,
                      suffix: stat.suffix,
                      decimals: stat.decimals,
                      style: big,
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              stat.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: fvFont(
                size: 17,
                color: Colors.white.withOpacity(0.95),
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Plans

class _PlansGrid extends StatelessWidget {
  const _PlansGrid({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final basic = FvReveal(
      delay: 260,
      child: _PlanCard(
        plan: Plans.basic,
        onSelect: () => context.go('/create?plan=${Plans.basic.id}'),
      ),
    );
    final premium = FvReveal(
      delay: 320,
      child: _PlanCard(
        plan: Plans.premium,
        onSelect: () => context.go('/create?plan=${Plans.premium.id}'),
      ),
    );

    if (!wide) {
      return Column(children: [premium, const SizedBox(height: 18), basic]);
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: basic),
          const SizedBox(width: 18),
          Expanded(child: premium),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.onSelect});

  final PlanInfo plan;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final dark = plan.popular;
    final fg = dark ? Colors.white : FvColors.ink;
    final sub = dark ? Colors.white.withOpacity(0.72) : FvColors.muted;

    return FvHoverCard(
      color: dark ? FvColors.blue : Colors.white,
      borderColor: dark ? null : FvColors.line,
      onTap: onSelect,
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  plan.name,
                  style: fvFont(size: 26, weight: FontWeight.w700, color: fg),
                ),
                const Spacer(),
                if (dark)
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
                      'Most popular',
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
            Text(plan.tagline, style: fvFont(size: 16, color: sub)),
            const SizedBox(height: 26),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      plan.priceLabel,
                      style: fvBigNumber(color: fg).copyWith(height: 1),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'USD / album',
                    style: fvFont(size: 15, color: sub),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            FvSolidButton(
              label: 'Choose ${plan.name}',
              hover: hover,
              background: dark ? Colors.white : FvColors.ink,
              foreground: dark ? FvColors.blue : Colors.white,
              onTap: onSelect,
            ),
            const SizedBox(height: 26),
            for (var i = 0; i < plan.features.length; i++)
              FvReveal(
                delay: 380 + i * 45,
                offset: 8,
                child: _CheckLine(
                  text: plan.features[i],
                  dark: dark,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CheckLine extends StatelessWidget {
  const _CheckLine({required this.text, required this.dark});

  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: dark
                  ? Colors.white.withOpacity(0.18)
                  : FvColors.green.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              size: 14,
              color: dark ? Colors.white : const Color(0xFF2E9D57),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: fvFont(
                size: 15.5,
                color: dark ? Colors.white : const Color(0xFF2B2B30),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Subscription (highly recommended)

class _ForeverCard extends StatefulWidget {
  const _ForeverCard();

  @override
  State<_ForeverCard> createState() => _ForeverCardState();
}

class _ForeverCardState extends State<_ForeverCard> {
  bool _yearly = true;

  @override
  Widget build(BuildContext context) {
    final price = _yearly ? SubscriptionPlan.yearly : SubscriptionPlan.monthly;

    return FvHoverCard(
      color: FvColors.charcoal,
      builder: (hover) => LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 820;

          final left = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FvShimmerBadge(label: 'Highly recommended'),
              const SizedBox(height: 18),
              Text(
                'Keep your memories forever.',
                style: fvFont(
                  size: wide ? 44 : 32,
                  color: Colors.white,
                  height: 1.1,
                  letterSpacing: -1.2,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Plans keep your album for ${Plans.basic.retentionDays} or '
                '${Plans.premium.retentionDays} days. With ${SubscriptionPlan.name} '
                'nothing is ever deleted: every album stays in the cloud and is always '
                'reachable from the same link or QR. Better safe in the cloud '
                'than lost in a phone or a chat. Your guests will thank you.',
                style: fvFont(
                  size: 17,
                  color: Colors.white.withOpacity(0.82),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < SubscriptionPlan.features.length; i++)
                    FvReveal(
                      delay: 500 + i * 60,
                      offset: 8,
                      child: _FeatureChip(feature: SubscriptionPlan.features[i]),
                    ),
                ],
              ),
            ],
          );

          final right = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FvIntervalSwitch(
                yearly: _yearly,
                dark: true,
                onChanged: (v) => setState(() => _yearly = v),
                monthlyLabel: 'Monthly',
                yearlyLabel: 'Yearly',
                badge: '-${SubscriptionPlan.yearlySavingsPercent}%',
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.2),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: Column(
                  key: ValueKey(_yearly),
                  crossAxisAlignment: wide
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Text(
                      price.priceLabel,
                      style: fvBigNumber(color: FvColors.lime).copyWith(height: 1),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'USD / ${price.unit} · all your albums',
                      style: fvFont(size: 15, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FvSolidButton(
                label: 'Get ${SubscriptionPlan.name}',
                hover: hover,
                background: FvColors.lime,
                onTap: () => context.go('/subscription'),
              ),
              const SizedBox(height: 12),
              Text(
                'Or add it when you create an album. Cancel any time; your '
                'albums go back to their plan period.',
                textAlign: wide ? TextAlign.right : TextAlign.left,
                style: fvFont(size: 13, color: Colors.white54, height: 1.4),
              ),
            ],
          );

          return Padding(
            padding: EdgeInsets.all(wide ? 40 : 26),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 3, child: left),
                      const SizedBox(width: 40),
                      Expanded(flex: 2, child: right),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [left, const SizedBox(height: 28), right],
                  ),
          );
        },
      ),
    );
  }
}

class _FeatureChip extends StatefulWidget {
  const _FeatureChip({required this.feature});

  final SubscriptionFeature feature;

  @override
  State<_FeatureChip> createState() => _FeatureChipState();
}

class _FeatureChipState extends State<_FeatureChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Tooltip(
        message: widget.feature.description,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(_hover ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withOpacity(0.14)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.feature.emoji, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  widget.feature.title,
                  style: fvFont(size: 14, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Video rule

class _VideoRuleStrip extends StatelessWidget {
  const _VideoRuleStrip();

  @override
  Widget build(BuildContext context) {
    return FvHoverCard(
      color: Colors.white,
      borderColor: FvColors.line,
      builder: (hover) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: hover ? FvColors.orange : FvColors.orange.withOpacity(0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.videocam_outlined,
                color: hover ? Colors.white : FvColors.orange,
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text:
                          'Each video can be up to ${Plans.maxVideoSeconds} seconds. ',
                      style: fvFont(size: 16.5, weight: FontWeight.w700),
                    ),
                    TextSpan(
                      text:
                          'Guests see this note before recording or picking a video. '
                          'Beyond that, photos, notes and audio have no limits.',
                      style: fvFont(size: 16.5, color: FvColors.muted, height: 1.45),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
