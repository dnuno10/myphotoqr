import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/plans.dart';
import '../../models/subscription.dart';
import '../../services/subscription_service.dart';
import '../../shared/ui/app_snackbars.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/ui/safe_user_messages.dart';
import '../../shared/widgets/app_shell.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key, this.checkout, this.sessionId});

  /// "success" or "canceled" when coming back from Stripe Checkout.
  final String? checkout;
  final String? sessionId;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  final _service = SubscriptionService.instance;

  bool _yearly = true;
  bool _busy = false;
  bool _syncing = false;
  late Future<void> _loading;

  @override
  void initState() {
    super.initState();
    _syncing = widget.checkout == 'success';
    _loading = _init();
  }

  Future<void> _init() async {
    if (widget.checkout == 'success') {
      try {
        // Confirm with Stripe right away instead of waiting for the webhook.
        for (var i = 0; i < 6; i++) {
          final sub = await _service.sync(sessionId: widget.sessionId);
          if (sub?.isActive ?? false) break;
          await Future<void>.delayed(const Duration(seconds: 2));
        }
        if (mounted && _service.isActive) {
          context.showTopRightSnackBar(
            'Welcome to ${SubscriptionPlan.name}! Your memories are safe forever.',
            type: ToastType.success,
          );
        }
      } catch (_) {
        await _service.load(force: true);
      } finally {
        if (mounted) setState(() => _syncing = false);
      }
      return;
    }

    if (widget.checkout == 'canceled') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.showTopRightSnackBar(
          'Checkout canceled. Nothing was charged.',
          type: ToastType.info,
        );
      });
    }
    await _service.load(force: true);
  }

  Future<void> _subscribe() async {
    setState(() => _busy = true);
    try {
      await _service.startCheckout(
        _yearly ? BillingInterval.year : BillingInterval.month,
      );
    } catch (e) {
      _toastError(e, 'We could not start checkout. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manage() async {
    setState(() => _busy = true);
    try {
      await _service.openBillingPortal();
    } catch (e) {
      _toastError(e, 'We could not open billing. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    setState(() => _syncing = true);
    try {
      await _service.sync();
    } catch (e) {
      _toastError(e, 'We could not refresh your subscription.');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _toastError(Object e, String fallback) {
    if (!mounted) return;
    context.showTopRightSnackBar(
      safeUserErrorMessage(e, fallback: fallback),
      type: ToastType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      current: ShellSection.subscription,
      child: ColoredBox(
        color: FvColors.bg,
        child: FutureBuilder<void>(
          future: _loading,
          builder: (context, snap) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
                final pad = wide ? 48.0 : 20.0;

                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(pad, 28, pad, 56),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      child: ValueListenableBuilder<UserSubscription?>(
                        valueListenable: _service.current,
                        builder: (context, sub, _) {
                          final active = sub?.isActive ?? false;
                          final waiting =
                              snap.connectionState != ConnectionState.done ||
                              _syncing;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const FvReveal(
                                child: FvEyebrow(SubscriptionPlan.name),
                              ),
                              const SizedBox(height: 26),
                              FvReveal(
                                delay: 80,
                                child: FvTitle(
                                  active
                                      ? 'Your memories are safe, forever.'
                                      : 'Keep every memory, forever.',
                                  wide: wide,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FvReveal(
                                delay: 120,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 700,
                                  ),
                                  child: Text(
                                    'One subscription for your whole account. '
                                    'Every album stays online and reachable from '
                                    'the same link or QR, plus the family features '
                                    'below. Better safe in the cloud than lost in a '
                                    'phone or a chat. Your guests will thank you.',
                                    style: fvFont(
                                      size: 18,
                                      color: FvColors.muted,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 32),
                              FvReveal(
                                delay: 180,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 350),
                                  child: waiting
                                      ? const _SyncingCard(key: ValueKey('sync'))
                                      : active
                                      ? _ActiveCard(
                                          key: const ValueKey('active'),
                                          sub: sub!,
                                          busy: _busy,
                                          onManage: _manage,
                                          onRefresh: _refresh,
                                        )
                                      : _CheckoutCard(
                                          key: const ValueKey('checkout'),
                                          yearly: _yearly,
                                          busy: _busy,
                                          lapsed: sub,
                                          onYearly: (v) =>
                                              setState(() => _yearly = v),
                                          onSubscribe: _subscribe,
                                          wide: wide,
                                        ),
                                ),
                              ),
                              const SizedBox(height: 40),
                              const FvReveal(
                                delay: 260,
                                child: FvEyebrow('Only with the subscription'),
                              ),
                              const SizedBox(height: 18),
                              _FeatureTable(active: active),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _SyncingCard extends StatelessWidget {
  const _SyncingCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: FvColors.line),
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(width: 14),
            Text('Checking your subscription...', style: fvFont(size: 16)),
          ],
        ),
      ),
    );
  }
}

class _CheckoutCard extends StatelessWidget {
  const _CheckoutCard({
    super.key,
    required this.yearly,
    required this.busy,
    required this.onYearly,
    required this.onSubscribe,
    required this.wide,
    this.lapsed,
  });

  final bool yearly;
  final bool busy;
  final ValueChanged<bool> onYearly;
  final VoidCallback onSubscribe;
  final bool wide;
  final UserSubscription? lapsed;

  @override
  Widget build(BuildContext context) {
    final price = yearly ? SubscriptionPlan.yearly : SubscriptionPlan.monthly;
    final perMonth = SubscriptionPlan.yearly.price / 12;

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FvShimmerBadge(label: 'Highly recommended'),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.25),
                end: Offset.zero,
              ).animate(anim),
              child: child,
            ),
          ),
          child: Row(
            key: ValueKey(yearly),
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(price.priceLabel, style: fvBigNumber(size: 72)),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'USD / ${price.unit}',
                  style: fvFont(size: 16, color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: yearly ? 1 : 0,
          child: Text(
            'Just \$${perMonth.toStringAsFixed(2)} a month, billed yearly. '
            'Save ${SubscriptionPlan.yearlySavingsPercent}%.',
            style: fvFont(size: 15, color: FvColors.lime, weight: FontWeight.w600),
          ),
        ),
        if (lapsed != null) ...[
          const SizedBox(height: 14),
          Text(
            'Your previous subscription ended. Subscribe again to bring every '
            'album back online.',
            style: fvFont(size: 14.5, color: Colors.white70, height: 1.4),
          ),
        ],
      ],
    );

    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FvIntervalSwitch(
          yearly: yearly,
          onChanged: onYearly,
          dark: true,
          monthlyLabel: 'Monthly',
          yearlyLabel: 'Yearly',
          badge: '-${SubscriptionPlan.yearlySavingsPercent}%',
        ),
        const SizedBox(height: 16),
        FvSolidButton(
          label: busy ? 'Opening checkout...' : 'Subscribe now',
          loading: busy,
          background: FvColors.lime,
          onTap: onSubscribe,
        ),
        const SizedBox(height: 10),
        Text(
          'Secure payment with Stripe. Cancel any time from "Manage billing".',
          textAlign: TextAlign.center,
          style: fvFont(size: 13, color: Colors.white54),
        ),
      ],
    );

    return FvHoverCard(
      color: FvColors.charcoal,
      builder: (hover) => Padding(
        padding: EdgeInsets.all(wide ? 40 : 26),
        child: wide
            ? Row(
                children: [
                  Expanded(flex: 3, child: left),
                  const SizedBox(width: 40),
                  Expanded(flex: 2, child: right),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [left, const SizedBox(height: 26), right],
              ),
      ),
    );
  }
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({
    super.key,
    required this.sub,
    required this.busy,
    required this.onManage,
    required this.onRefresh,
  });

  final UserSubscription sub;
  final bool busy;
  final VoidCallback onManage;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final end = sub.currentPeriodEnd;
    final date = end == null ? null : DateFormat.yMMMMd().format(end.toLocal());
    final String status;
    if (sub.isPastDue) {
      status = 'Payment issue: please update your card to keep your albums online.';
    } else if (sub.cancelAtPeriodEnd) {
      status = date == null
          ? 'Canceled. Active until the end of the period.'
          : 'Canceled. Active until $date. Renew any time.';
    } else {
      status = date == null ? 'Active' : 'Renews on $date';
    }

    return FvHoverCard(
      color: sub.isPastDue ? FvColors.orange : FvColors.blue,
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(34),
        child: Wrap(
          spacing: 30,
          runSpacing: 24,
          crossAxisAlignment: WrapCrossAlignment.end,
          alignment: WrapAlignment.spaceBetween,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedRotation(
                        turns: hover ? -0.06 : 0,
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutBack,
                        child: const Icon(
                          Icons.verified_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        SubscriptionPlan.name,
                        style: fvFont(
                          size: 22,
                          weight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(sub.price.priceLabel, style: fvBigNumber()),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          '/ ${sub.price.unit}',
                          style: fvFont(size: 16, color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    status,
                    style: fvFont(size: 17, color: Colors.white, height: 1.35),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 280,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FvSolidButton(
                    label: 'Manage billing',
                    loading: busy,
                    background: Colors.white,
                    foreground: sub.isPastDue ? FvColors.orange : FvColors.blue,
                    onTap: onManage,
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: onRefresh,
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      'Refresh status',
                      style: fvFont(size: 14, color: Colors.white),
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
}

class _FeatureTable extends StatelessWidget {
  const _FeatureTable({required this.active});

  final bool active;

  static const _links = <int, String>{
    5: '/memories?tab=recaps',
    6: '/memories?tab=collections',
    7: '/memories?tab=recaps',
    8: '/memories',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: FvColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: const Color(0xFFF7F7F8),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Feature',
                    style: fvFont(size: 14, weight: FontWeight.w700, color: FvColors.muted),
                  ),
                ),
                Text(
                  'Subscription',
                  style: fvFont(size: 14, weight: FontWeight.w700, color: FvColors.muted),
                ),
              ],
            ),
          ),
          for (var i = 0; i < SubscriptionPlan.features.length; i++)
            FvReveal(
              delay: 300 + i * 60,
              offset: 10,
              child: _FeatureRow(
                feature: SubscriptionPlan.features[i],
                color: FvColors.cards[i % FvColors.cards.length],
                last: i == SubscriptionPlan.features.length - 1,
                onTap: active && _links[i] != null
                    ? () => context.go(_links[i]!)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatefulWidget {
  const _FeatureRow({
    required this.feature,
    required this.color,
    required this.last,
    this.onTap,
  });

  final SubscriptionFeature feature;
  final Color color;
  final bool last;
  final VoidCallback? onTap;

  @override
  State<_FeatureRow> createState() => _FeatureRowState();
}

class _FeatureRowState extends State<_FeatureRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          decoration: BoxDecoration(
            color: _hover ? widget.color.withOpacity(0.07) : Colors.white,
            border: widget.last
                ? null
                : const Border(bottom: BorderSide(color: Color(0xFFEEEEF0))),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _hover ? widget.color : widget.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: AnimatedScale(
                    scale: _hover ? 1.15 : 1,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    child: Text(
                      widget.feature.emoji,
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.feature.title,
                      style: fvFont(size: 16.5, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.feature.description,
                      style: fvFont(size: 14.5, color: FvColors.muted, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: _hover ? FvColors.ink : const Color(0xFFEAF7EE),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: _hover ? Colors.white : const Color(0xFF2E9D57),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Included',
                      style: fvFont(
                        size: 13,
                        weight: FontWeight.w700,
                        color: _hover ? Colors.white : const Color(0xFF2E9D57),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
