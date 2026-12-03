// Shared Stripe subscription helpers for MyPhotoQR Edge Functions.

import Stripe from "https://esm.sh/stripe@16.12.0?target=deno";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

export const SUBSCRIPTION_PRODUCT_ID = "prod_VIZQxIJM5P3b6o";

// Server-side source of truth: the client only says "month" or "year".
export const SUBSCRIPTION_PRICES: Record<"month" | "year", string> = {
  month: "price_1UiNgf3kPVs6fjFLqr22TPKE", // $2.99 / month
  year: "price_1UiNgf3kPVs6fjFLoI6kk3uj", // $19.99 / year
};

export const ALBUM_PLAN_PRICES: Record<"basic" | "premium", string> = {
  basic: "price_1UBf9h3kPVs6fjFLaoNK5y7u",
  premium: "price_1UHyG63kPVs6fjFLBIPwCsSo",
};

export const ALBUM_PLAN_RETENTION_DAYS: Record<"basic" | "premium", number> = {
  basic: 30,
  premium: 60,
};

const ACTIVE_STATUSES = new Set(["active", "trialing", "past_due"]);

export function normalizeInterval(value: unknown): "month" | "year" | null {
  if (value === "month" || value === "monthly") return "month";
  if (value === "year" || value === "yearly" || value === "annual") {
    return "year";
  }
  return null;
}

export function isSubscriptionPrice(priceId: string | undefined | null) {
  return !!priceId && Object.values(SUBSCRIPTION_PRICES).includes(priceId);
}

/** Ensures a public.users row exists for the auth user and returns its id. */
export async function ensureAppUserId(
  admin: SupabaseClient,
  authUserId: string,
  email?: string | null,
): Promise<string | null> {
  const { data: existing, error } = await admin
    .from("users")
    .select("id")
    .eq("auth_user_id", authUserId)
    .maybeSingle();
  if (error) throw error;
  if (existing?.id) return existing.id as string;

  let resolvedEmail = email ?? null;
  if (!resolvedEmail) {
    const { data } = await admin.auth.admin.getUserById(authUserId);
    resolvedEmail = data.user?.email ?? null;
  }
  if (!resolvedEmail) return null;

  const { data: created, error: createError } = await admin
    .from("users")
    .upsert(
      { auth_user_id: authUserId, email: resolvedEmail },
      { onConflict: "auth_user_id" },
    )
    .select("id")
    .single();
  if (createError) throw createError;
  return created.id as string;
}

/** Stripe customer already linked to this auth user, if any. */
export async function findStripeCustomerId(
  admin: SupabaseClient,
  authUserId: string,
): Promise<string | null> {
  const { data: sub } = await admin
    .from("subscriptions")
    .select("stripe_customer_id")
    .eq("user_id", authUserId)
    .not("stripe_customer_id", "is", null)
    .order("updated_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (sub?.stripe_customer_id) return sub.stripe_customer_id as string;

  const { data: appUser } = await admin
    .from("users")
    .select("id")
    .eq("auth_user_id", authUserId)
    .maybeSingle();
  if (!appUser?.id) return null;

  const { data: customer } = await admin
    .from("stripe_customers")
    .select("stripe_customer_id")
    .eq("user_id", appUser.id)
    .maybeSingle();
  return (customer?.stripe_customer_id as string | undefined) ?? null;
}

/** Auth user that owns a Stripe customer, from our own tables. */
export async function findAuthUserIdByCustomer(
  admin: SupabaseClient,
  customerId: string,
): Promise<string | null> {
  const { data: sub } = await admin
    .from("subscriptions")
    .select("user_id")
    .eq("stripe_customer_id", customerId)
    .limit(1)
    .maybeSingle();
  if (sub?.user_id) return sub.user_id as string;

  const { data: customer } = await admin
    .from("stripe_customers")
    .select("user_id, users(auth_user_id)")
    .eq("stripe_customer_id", customerId)
    .maybeSingle();
  // deno-lint-ignore no-explicit-any
  const authId = (customer as any)?.users?.auth_user_id;
  return (authId as string | undefined) ?? null;
}

export async function hasActiveSubscription(
  admin: SupabaseClient,
  authUserId: string,
): Promise<boolean> {
  const { data } = await admin
    .from("subscriptions")
    .select("status, current_period_end")
    .eq("user_id", authUserId)
    .eq("stripe_product_id", SUBSCRIPTION_PRODUCT_ID);

  const graceMs = 3 * 24 * 60 * 60 * 1000;
  return (data ?? []).some((row) => {
    if (!ACTIVE_STATUSES.has(row.status as string)) return false;
    if (!row.current_period_end) return true;
    return new Date(row.current_period_end as string).getTime() >
      Date.now() - graceMs;
  });
}

/**
 * Stores the Stripe subscription in public.subscriptions.
 * Ignores subscriptions that are not for the MyPhotoQR Forever product.
 */
export async function upsertSubscription(
  admin: SupabaseClient,
  {
    authUserId,
    subscription,
  }: { authUserId: string; subscription: Stripe.Subscription },
): Promise<boolean> {
  const item = subscription.items.data.find((i: Stripe.SubscriptionItem) => {
    const product = i.price?.product;
    const productId = typeof product === "string" ? product : product?.id;
    return productId === SUBSCRIPTION_PRODUCT_ID ||
      isSubscriptionPrice(i.price?.id);
  });
  if (!item) return false;

  const customerId = typeof subscription.customer === "string"
    ? subscription.customer
    : subscription.customer.id;

  // `current_period_end` lives on the subscription in older API versions and
  // on the item in newer ones.
  // deno-lint-ignore no-explicit-any
  const periodEndUnix = (subscription as any).current_period_end ??
    // deno-lint-ignore no-explicit-any
    (item as any).current_period_end ?? null;

  const interval = item.price?.recurring?.interval;

  const { error } = await admin.from("subscriptions").upsert(
    {
      user_id: authUserId,
      stripe_customer_id: customerId,
      stripe_subscription_id: subscription.id,
      stripe_product_id: SUBSCRIPTION_PRODUCT_ID,
      stripe_price_id: item.price?.id ?? null,
      status: subscription.status,
      billing_interval: interval === "month" || interval === "year"
        ? interval
        : null,
      cancel_at_period_end: subscription.cancel_at_period_end ?? false,
      canceled_at: subscription.canceled_at
        ? new Date(subscription.canceled_at * 1000).toISOString()
        : null,
      current_period_end: periodEndUnix
        ? new Date(periodEndUnix * 1000).toISOString()
        : null,
      updated_at: new Date().toISOString(),
    },
    { onConflict: "stripe_subscription_id" },
  );
  if (error) throw error;

  await linkStripeCustomer(admin, authUserId, customerId);
  return true;
}

export async function linkStripeCustomer(
  admin: SupabaseClient,
  authUserId: string,
  customerId: string,
) {
  const appUserId = await ensureAppUserId(admin, authUserId);
  if (!appUserId) return;

  const { error } = await admin.from("stripe_customers").upsert(
    {
      user_id: appUserId,
      stripe_customer_id: customerId,
      updated_at: new Date().toISOString(),
    },
    { onConflict: "user_id" },
  );
  if (error) console.error("stripe_customers upsert failed", error.message);
}
