import '../core/plans.dart';

class UserSubscription {
  const UserSubscription({
    required this.id,
    required this.status,
    this.stripePriceId,
    this.billingInterval,
    this.currentPeriodEnd,
    this.cancelAtPeriodEnd = false,
  });

  final String id;
  final String status;
  final String? stripePriceId;
  final BillingInterval? billingInterval;
  final DateTime? currentPeriodEnd;
  final bool cancelAtPeriodEnd;

  static const _activeStatuses = {'active', 'trialing', 'past_due'};

  /// Mirrors public.user_has_active_subscription (3-day renewal grace).
  bool get isActive {
    if (!_activeStatuses.contains(status)) return false;
    final end = currentPeriodEnd;
    if (end == null) return true;
    return end.isAfter(DateTime.now().subtract(const Duration(days: 3)));
  }

  bool get isPastDue => status == 'past_due';

  SubscriptionPrice get price => billingInterval == BillingInterval.year
      ? SubscriptionPlan.yearly
      : SubscriptionPlan.monthly;

  factory UserSubscription.fromJson(Map<String, dynamic> json) {
    final interval = json['billing_interval']?.toString();
    final priceId = json['stripe_price_id']?.toString();
    return UserSubscription(
      id: json['id'].toString(),
      status: json['status']?.toString() ?? 'inactive',
      stripePriceId: priceId,
      billingInterval: interval == 'year' ||
              priceId == SubscriptionPlan.yearly.priceId
          ? BillingInterval.year
          : interval == 'month' || priceId == SubscriptionPlan.monthly.priceId
          ? BillingInterval.month
          : null,
      currentPeriodEnd: json['current_period_end'] == null
          ? null
          : DateTime.tryParse(json['current_period_end'].toString()),
      cancelAtPeriodEnd: json['cancel_at_period_end'] ?? false,
    );
  }
}

class AlbumCollection {
  const AlbumCollection({
    required this.id,
    required this.name,
    this.emoji,
    required this.color,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final String? emoji;
  final String color;
  final int sortOrder;

  factory AlbumCollection.fromJson(Map<String, dynamic> json) {
    return AlbumCollection(
      id: json['id'].toString(),
      name: json['name']?.toString() ?? '',
      emoji: json['emoji']?.toString(),
      color: json['color']?.toString() ?? '#2456F5',
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.albumId,
    required this.email,
    this.name,
    this.relationship,
    this.invitedAt,
    this.inviteCount = 0,
    this.lastInviteError,
  });

  final String id;
  final String albumId;
  final String email;
  final String? name;
  final String? relationship;
  final DateTime? invitedAt;
  final int inviteCount;
  final String? lastInviteError;

  String get displayName =>
      (name ?? '').trim().isNotEmpty ? name!.trim() : email;

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: json['id'].toString(),
      albumId: json['album_id'].toString(),
      email: json['email']?.toString() ?? '',
      name: json['name']?.toString(),
      relationship: json['relationship']?.toString(),
      invitedAt: json['invited_at'] == null
          ? null
          : DateTime.tryParse(json['invited_at'].toString()),
      inviteCount: (json['invite_count'] as num?)?.toInt() ?? 0,
      lastInviteError: json['last_invite_error']?.toString(),
    );
  }
}
