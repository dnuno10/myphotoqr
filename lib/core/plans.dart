import 'app_config.dart';

enum AlbumPlan { basic, premium }

class PlanInfo {
  const PlanInfo({
    required this.plan,
    required this.name,
    required this.price,
    required this.tagline,
    required this.retentionDays,
    required this.priceId,
    required this.features,
    this.popular = false,
  });

  final AlbumPlan plan;
  final String name;
  final double price;
  final String tagline;
  final int retentionDays;
  final String priceId;
  final List<String> features;
  final bool popular;

  String get priceLabel => '\$${price.toStringAsFixed(2)}';
  String get id => plan.name;
}

class Plans {
  static const basic = PlanInfo(
    plan: AlbumPlan.basic,
    name: 'Basic',
    price: 9.99,
    tagline: 'Everything you need to collect memories.',
    retentionDays: 30,
    priceId: AppConfig.stripeAlbumPriceId,
    features: [
      '1 event album',
      'QR code and share links for guests',
      'Guest uploads from the browser',
      'Photos, notes and audio memories',
      'Videos up to 20 seconds each',
      'Live gallery and live slideshow',
      'Up to 300 uploads',
      'Stored in the cloud for 30 days after the event',
      'Email support within 24–48 business hours',
    ],
  );

  static const premium = PlanInfo(
    plan: AlbumPlan.premium,
    name: 'Premium',
    price: 19.99,
    tagline: 'More room, more time and full control.',
    retentionDays: 60,
    priceId: AppConfig.stripePremiumPriceId,
    popular: true,
    features: [
      'Everything in Basic',
      'Unlimited uploads: photos, notes and audio',
      'Unlimited videos (up to 20 seconds each)',
      'Full ZIP export of photos and videos',
      'Custom QR code',
      'No MyPhotoQR watermark',
      'Moderation tools: approve, hide or auto-approve',
      'Stored in the cloud for 60 days after the event',
      'Priority email support',
    ],
  );

  static const all = [basic, premium];

  static PlanInfo byId(String? id) {
    return all.firstWhere((p) => p.id == id, orElse: () => basic);
  }

  /// Max length for each guest video. Everything else is unlimited.
  static const maxVideoSeconds = 20;
}

enum BillingInterval { month, year }

class SubscriptionPrice {
  const SubscriptionPrice({
    required this.interval,
    required this.price,
    required this.priceId,
  });

  final BillingInterval interval;
  final double price;
  final String priceId;

  String get priceLabel => '\$${price.toStringAsFixed(2)}';
  String get shortUnit => interval == BillingInterval.month ? '/mo' : '/yr';
  String get unit => interval == BillingInterval.month ? 'month' : 'year';

  /// Value sent to the Edge Function ("month" or "year").
  String get apiValue => interval.name;
}

class SubscriptionFeature {
  const SubscriptionFeature(this.emoji, this.title, this.description);

  final String emoji;
  final String title;
  final String description;
}

/// MyPhotoQR Forever: account-wide subscription. Every feature below is
/// available only while it is active.
class SubscriptionPlan {
  static const name = 'MyPhotoQR Forever';

  static const monthly = SubscriptionPrice(
    interval: BillingInterval.month,
    price: 2.99,
    priceId: AppConfig.stripeSubscriptionMonthlyPriceId,
  );

  static const yearly = SubscriptionPrice(
    interval: BillingInterval.year,
    price: 19.99,
    priceId: AppConfig.stripeSubscriptionYearlyPriceId,
  );

  static SubscriptionPrice of(BillingInterval interval) =>
      interval == BillingInterval.month ? monthly : yearly;

  /// Yearly saving compared with paying monthly (e.g. 44).
  static int get yearlySavingsPercent =>
      ((1 - yearly.price / (monthly.price * 12)) * 100).round();

  static const features = [
    SubscriptionFeature(
      '♾️',
      'Digital album, always available',
      'Every album stays online while your subscription is active. Nothing is deleted.',
    ),
    SubscriptionFeature(
      '🔗',
      'Custom gallery URL',
      'Choose your own album link. Old links and printed QR codes keep working.',
    ),
    SubscriptionFeature(
      '📤',
      'Continuous photo and video uploads',
      'Family and guests can keep adding memories long after the event.',
    ),
    SubscriptionFeature(
      '👨‍👩‍👧',
      'Permanent family invitations',
      'Invite relatives by email to an album that never expires.',
    ),
    SubscriptionFeature(
      '🎂',
      'Automatic anniversary emails',
      'Every year on the event date, you and your family get a memory email.',
    ),
    SubscriptionFeature(
      '🗓️',
      'Yearly memory recaps',
      'Each year in review: your events, best photos and messages.',
    ),
    SubscriptionFeature(
      '🗂️',
      'Family album organization',
      'Group albums into family collections: Weddings, Kids, Travel...',
    ),
    SubscriptionFeature(
      '🎞️',
      'Digital photo presentations',
      'Play any album or year as a full-screen presentation.',
    ),
    SubscriptionFeature(
      '🕰️',
      'Memories timeline',
      'All your events and memories on one timeline.',
    ),
  ];
}
