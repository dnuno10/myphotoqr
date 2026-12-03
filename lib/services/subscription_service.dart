import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_config.dart';
import '../core/plans.dart';
import '../core/supabase_client.dart';
import '../models/subscription.dart';
import 'payment_service.dart';

/// Account-wide MyPhotoQR Forever subscription.
///
/// The source of truth is public.subscriptions (written only by Edge
/// Functions). Writes that need the subscription are also enforced by RLS
/// and triggers in the database; this class is for UI state.
class SubscriptionService {
  SubscriptionService._();
  static final instance = SubscriptionService._();

  /// Latest known subscription for the signed-in user (null = none).
  final ValueNotifier<UserSubscription?> current = ValueNotifier(null);
  bool _loaded = false;
  String? _loadedForUser;

  bool get isActive => current.value?.isActive ?? false;

  Future<UserSubscription?> load({bool force = false}) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) {
      current.value = null;
      return null;
    }
    if (_loaded && !force && _loadedForUser == userId) return current.value;

    final rows = await supabase
        .from('subscriptions')
        .select()
        .eq('user_id', userId)
        .eq('stripe_product_id', AppConfig.stripeSubscriptionProductId)
        .order('updated_at', ascending: false);

    final subs = (rows as List)
        .map((r) => UserSubscription.fromJson(r as Map<String, dynamic>))
        .toList();

    // Prefer an active subscription over older canceled ones.
    final active = subs.where((s) => s.isActive);
    current.value = active.isNotEmpty
        ? active.first
        : (subs.isNotEmpty ? subs.first : null);
    _loaded = true;
    _loadedForUser = userId;
    return current.value;
  }

  Future<bool> ensureLoadedIsActive() async {
    try {
      await load();
    } catch (_) {
      // Treat as not subscribed; the database still enforces access.
    }
    return isActive;
  }

  /// Opens Stripe Checkout for the subscription.
  Future<void> startCheckout(BillingInterval interval) async {
    final data = await _invoke({
      'mode': 'subscribe',
      'interval': SubscriptionPlan.of(interval).apiValue,
    });

    if (data['error'] == 'already_subscribed') {
      await sync();
      throw const PaymentUserMessageException(
        'Your subscription is already active.',
      );
    }

    await _open(data['url']?.toString());
  }

  /// Pulls the latest status from Stripe (right after checkout, or "Refresh").
  Future<UserSubscription?> sync({String? sessionId}) async {
    await _invoke({
      'mode': 'sync_subscription',
      if (sessionId != null && sessionId.isNotEmpty) 'session_id': sessionId,
    });
    return load(force: true);
  }

  /// Stripe customer portal: change plan, update card, cancel, invoices.
  Future<void> openBillingPortal() async {
    final data = await _invoke({'mode': 'portal'});
    if (data['error'] == 'no_customer') {
      throw const PaymentUserMessageException(
        'We could not find your billing account yet. Please try again in a minute.',
      );
    }
    await _open(data['url']?.toString());
  }

  void clear() {
    current.value = null;
    _loaded = false;
    _loadedForUser = null;
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    try {
      final response = await supabase.functions.invoke(
        'stripe-checkout-myphotoqr',
        body: body,
      );
      final data = response.data;
      if (data is Map) return data.cast<String, dynamic>();
      return const {};
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] != null) {
        return details.cast<String, dynamic>();
      }
      throw const PaymentUserMessageException(
        'Billing is not available right now. Please try again in a moment.',
      );
    }
  }

  Future<void> _open(String? url) async {
    if (url == null || url.isEmpty) {
      throw const PaymentUserMessageException(
        'We could not start checkout. Please try again in a moment.',
      );
    }
    final opened = await launchUrl(
      Uri.parse(url),
      webOnlyWindowName: '_self',
      mode: LaunchMode.platformDefault,
    );
    if (!opened) {
      throw const PaymentUserMessageException(
        'We could not open checkout. Please allow pop-ups or try again.',
      );
    }
  }
}

/// Maps database errors raised by the subscription guards to friendly text.
String? subscriptionErrorMessage(Object error) {
  final raw = error is PostgrestException
      ? '${error.message} ${error.hint ?? ''}'
      : error.toString();
  if (raw.contains('subscription_required') || raw.contains('42501')) {
    return 'This feature needs an active ${SubscriptionPlan.name} subscription.';
  }
  if (raw.contains('slug_unavailable')) {
    return 'That URL is not available. Use 3-60 lowercase letters, numbers or dashes.';
  }
  if (raw.contains('album_expired')) {
    return 'This album is no longer accepting memories.';
  }
  if (raw.contains('family_limit_reached')) {
    return 'You can invite up to 100 family members per album.';
  }
  if (raw.contains('23505')) {
    return 'That one already exists.';
  }
  return null;
}
