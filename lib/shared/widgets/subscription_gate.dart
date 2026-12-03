import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/plans.dart';
import '../../models/subscription.dart';
import '../../services/subscription_service.dart';
import '../ui/forever_style.dart';

/// Shows [child] only with an active subscription; otherwise a paywall that
/// explains the feature and links to /subscription.
class SubscriptionGate extends StatefulWidget {
  const SubscriptionGate({
    super.key,
    required this.feature,
    required this.child,
    this.emoji = '✨',
  });

  final String feature;
  final String emoji;
  final Widget child;

  @override
  State<SubscriptionGate> createState() => _SubscriptionGateState();
}

class _SubscriptionGateState extends State<SubscriptionGate> {
  late final Future<bool> _ready =
      SubscriptionService.instance.ensureLoadedIsActive();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _ready,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
        }
        return ValueListenableBuilder<UserSubscription?>(
          valueListenable: SubscriptionService.instance.current,
          builder: (context, sub, _) {
            if (sub?.isActive ?? false) return widget.child;
            return _Paywall(feature: widget.feature, emoji: widget.emoji);
          },
        );
      },
    );
  }
}

class _Paywall extends StatelessWidget {
  const _Paywall({required this.feature, required this.emoji});

  final String feature;
  final String emoji;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: FvColors.bg,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: FvReveal(
              child: FvHoverCard(
                color: FvColors.charcoal,
                onTap: () => context.go('/subscription'),
                builder: (hover) => Padding(
                  padding: const EdgeInsets.all(34),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FvShimmerBadge(
                        label: 'Subscription only',
                        icon: Icons.lock_rounded,
                      ),
                      const SizedBox(height: 20),
                      AnimatedScale(
                        scale: hover ? 1.15 : 1,
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutBack,
                        child: Text(emoji, style: const TextStyle(fontSize: 44)),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        feature,
                        style: fvFont(
                          size: 36,
                          color: Colors.white,
                          height: 1.1,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Part of ${SubscriptionPlan.name}: keep every album '
                        'available forever and unlock family features for '
                        '${SubscriptionPlan.monthly.priceLabel}/month or '
                        '${SubscriptionPlan.yearly.priceLabel}/year.',
                        style: fvFont(
                          size: 16.5,
                          color: Colors.white.withOpacity(0.8),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      FvSolidButton(
                        label: 'See the subscription',
                        hover: hover,
                        background: FvColors.lime,
                        onTap: () => context.go('/subscription'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
