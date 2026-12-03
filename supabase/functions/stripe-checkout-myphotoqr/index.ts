// supabase/functions/stripe-checkout/index.ts
// supabase/functions/stripe-checkout-myphotoqr/index.ts

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import Stripe from "https://esm.sh/stripe@16.12.0?target=deno";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import {
  ALBUM_PLAN_PRICES,
  ALBUM_PLAN_RETENTION_DAYS,
  findStripeCustomerId,
  hasActiveSubscription,
  normalizeInterval,
  SUBSCRIPTION_PRICES,
  upsertSubscription,
} from "../_shared/subscription.ts";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!, {
  apiVersion: "2024-06-20",
});

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const appBaseUrl = Deno.env.get("APP_PUBLIC_BASE_URL") ??
  "https://app.myphotoqr.com";

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

serve(async (req) => {
  try {
    if (req.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const authHeader = req.headers.get("Authorization");

    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Missing authorization header" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      global: {
        headers: {
          Authorization: authHeader,
        },
      },
    });

    const {
      data: { user },
      error: userError,
    } = await supabase.auth.getUser();

    if (userError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const requestMode = body.mode;

    if (requestMode === "create_album") {
      const priceId = body.price_id;
      const successUrl = body.success_url;
      const cancelUrl = body.cancel_url;
      const albumMeta = body.album;

      if (!priceId || !successUrl || !cancelUrl || !albumMeta) {
        return new Response(
          JSON.stringify({ error: "Missing required fields" }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        );
      }

      // Never trust the client with prices: the plan decides the price.
      const plan = albumMeta.album_plan === "premium" ? "premium" : "basic";
      if (priceId !== ALBUM_PLAN_PRICES[plan]) {
        return json({ error: "invalid_price" }, 400);
      }

      const metadata: Record<string, string> = {
        supabase_user_id: user.id,
        ...albumMeta,
        album_plan: plan,
      };

      const admin = createClient(supabaseUrl, serviceRoleKey);
      const interval = normalizeInterval(body.subscription_interval);
      // Already subscribed: the album is covered, do not sell it twice.
      const withSubscription = interval !== null &&
        !(await hasActiveSubscription(admin, user.id));
      const customerId = await findStripeCustomerId(admin, user.id);

      metadata.album_subscription = withSubscription ? interval! : "none";

      // A recurring price requires subscription mode; the one-time album
      // price is charged on the first invoice together with it.
      const session = await stripe.checkout.sessions.create({
        mode: withSubscription ? "subscription" : "payment",
        line_items: [
          { price: priceId, quantity: 1 },
          ...(withSubscription
            ? [{ price: SUBSCRIPTION_PRICES[interval!], quantity: 1 }]
            : []),
        ],
        success_url: successUrl,
        cancel_url: cancelUrl,
        client_reference_id: user.id,
        ...(customerId
          ? { customer: customerId }
          : { customer_email: user.email ?? undefined }),
        metadata,
        allow_promotion_codes: true,
        ...(withSubscription
          ? {
            subscription_data: {
              metadata: { supabase_user_id: user.id, kind: "forever" },
            },
          }
          : {}),
      });

      return json({ url: session.url });
    }

    if (requestMode === "subscribe") {
      const interval = normalizeInterval(body.interval);
      if (!interval) return json({ error: "invalid_interval" }, 400);

      const admin = createClient(supabaseUrl, serviceRoleKey);
      if (await hasActiveSubscription(admin, user.id)) {
        return json({ error: "already_subscribed" }, 409);
      }

      const customerId = await findStripeCustomerId(admin, user.id);

      const session = await stripe.checkout.sessions.create({
        mode: "subscription",
        line_items: [{ price: SUBSCRIPTION_PRICES[interval], quantity: 1 }],
        success_url:
          `${appBaseUrl}/subscription?checkout=success&session_id={CHECKOUT_SESSION_ID}`,
        cancel_url: `${appBaseUrl}/subscription?checkout=canceled`,
        client_reference_id: user.id,
        ...(customerId
          ? { customer: customerId }
          : { customer_email: user.email ?? undefined }),
        allow_promotion_codes: true,
        metadata: { supabase_user_id: user.id, kind: "forever" },
        subscription_data: {
          metadata: { supabase_user_id: user.id, kind: "forever" },
        },
      });

      return json({ url: session.url });
    }

    if (requestMode === "sync_subscription") {
      // Pulls the latest state from Stripe so the UI does not depend on
      // webhook latency right after checkout.
      const admin = createClient(supabaseUrl, serviceRoleKey);
      const sessionId = typeof body.session_id === "string"
        ? body.session_id
        : null;

      if (sessionId) {
        const session = await stripe.checkout.sessions.retrieve(sessionId);
        const owner = session.metadata?.supabase_user_id ??
          session.client_reference_id;
        if (owner !== user.id) return json({ error: "Unauthorized" }, 401);

        const subscriptionId = typeof session.subscription === "string"
          ? session.subscription
          : session.subscription?.id;
        if (subscriptionId) {
          const subscription = await stripe.subscriptions.retrieve(
            subscriptionId,
          );
          await upsertSubscription(admin, { authUserId: user.id, subscription });
        }
      } else {
        const customerId = await findStripeCustomerId(admin, user.id);
        if (customerId) {
          const list = await stripe.subscriptions.list({
            customer: customerId,
            status: "all",
            limit: 20,
          });
          for (const subscription of list.data) {
            await upsertSubscription(admin, {
              authUserId: user.id,
              subscription,
            });
          }
        }
      }

      return json({ active: await hasActiveSubscription(admin, user.id) });
    }

    if (requestMode === "portal") {
      const admin = createClient(supabaseUrl, serviceRoleKey);
      const customerId = await findStripeCustomerId(admin, user.id);
      if (!customerId) return json({ error: "no_customer" }, 404);

      const portal = await stripe.billingPortal.sessions.create({
        customer: customerId,
        return_url: `${appBaseUrl}/subscription`,
      });
      return json({ url: portal.url });
    }

    if (requestMode === "get_album_result") {
      const sessionId = body.session_id;
      if (!sessionId) {
        return new Response(JSON.stringify({ error: "Missing session_id" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const session = await stripe.checkout.sessions.retrieve(sessionId);

      const sessionUserId = session.metadata?.supabase_user_id;
      if (!sessionUserId || sessionUserId !== user.id) {
        return new Response(JSON.stringify({ error: "Unauthorized" }), {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const paymentStatus = session.payment_status ?? "unpaid";
      if (paymentStatus !== "paid" && paymentStatus !== "no_payment_required") {
        return new Response(
          JSON.stringify({
            status: "pending",
            message: "Waiting for payment confirmation.",
          }),
          {
            status: 200,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        );
      }

      const existingAlbumId = session.metadata?.album_id;
      if (existingAlbumId && existingAlbumId.length > 0) {
        return new Response(
          JSON.stringify({
            status: "paid",
            album_id: existingAlbumId,
            message: "Album created.",
          }),
          {
            status: 200,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        );
      }

      const adminSupabase = createClient(supabaseUrl, serviceRoleKey);

      const albumTitle = (session.metadata?.album_title ?? "").trim() || "Album";
      const albumEventType = session.metadata?.album_event_type ?? "other";
      const albumEventTypeLabelRaw =
        session.metadata?.album_event_type_label ?? "";
      const albumDescription = session.metadata?.album_description ?? null;
      const albumEventLocation = session.metadata?.album_event_location ?? null;
      const albumEventDate = session.metadata?.album_event_date ?? null;
      const albumThemeColor = session.metadata?.album_theme_color ?? "#111827";
      const albumThemeBgColor =
        session.metadata?.album_theme_background_color ?? "#ffffff";
      const albumThemeColorModeRaw =
        session.metadata?.album_theme_color_mode ?? "solid";
      const albumThemeBackgroundModeRaw =
        session.metadata?.album_theme_background_mode ?? "solid";
      const albumThemeColorGradientRaw =
        session.metadata?.album_theme_color_gradient ?? "";
      const albumThemeBackgroundGradientRaw =
        session.metadata?.album_theme_background_gradient ?? "";
      const albumThemeEmojiRaw = session.metadata?.album_theme_emoji ?? "";
      const codeProtected =
        (session.metadata?.album_code_protected ?? "false") === "true";
      const guestCodeHash = session.metadata?.album_guest_code_hash ?? null;
      const albumPlan = session.metadata?.album_plan === "premium"
        ? "premium"
        : "basic";
      const uploadEnabled =
        (session.metadata?.album_upload_enabled ?? "true") !== "false";
      // Moderation is a Premium feature.
      const moderationEnabled = albumPlan === "premium" &&
        (session.metadata?.album_moderation_enabled ?? "false") === "true";

      const albumThemeColorMode = normalizeMode(albumThemeColorModeRaw);
      const albumThemeBackgroundMode = normalizeMode(albumThemeBackgroundModeRaw);
      const albumThemeColorGradient = albumThemeColorMode === "gradient"
        ? safeJsonParse(albumThemeColorGradientRaw)
        : null;
      const albumThemeBackgroundGradient = albumThemeBackgroundMode === "gradient"
        ? safeJsonParse(albumThemeBackgroundGradientRaw)
        : null;

      // Ensure app user row exists (same logic as AlbumService.getOrCreateCurrentUser).
      const { data: existingUser, error: existingUserError } = await adminSupabase
        .from("users")
        .select()
        .eq("auth_user_id", user.id)
        .maybeSingle();

      if (existingUserError) throw existingUserError;

      let appUser = existingUser;

      if (!appUser) {
        const { data: createdUser, error: createdUserError } = await adminSupabase
          .from("users")
          .insert({ auth_user_id: user.id, email: user.email })
          .select()
          .single();

        if (createdUserError) throw createdUserError;
        appUser = createdUser;
      }

      const slug = slugify(albumTitle);

      const insertPayload: Record<string, unknown> = {
        user_id: appUser.id,
        title: albumTitle.trim(),
        slug,
        description: albumDescription?.trim() ?? null,
        event_type: albumEventType,
        event_type_label:
          albumEventTypeLabelRaw.trim().length > 0
            ? albumEventTypeLabelRaw.trim()
            : null,
        event_date: albumEventDate,
        event_location: albumEventLocation?.trim() ?? null,
        theme_emoji:
          albumThemeEmojiRaw.trim().length > 0 ? albumThemeEmojiRaw.trim() : null,
        theme_color: albumThemeColor,
        theme_background_color: albumThemeBgColor,
        theme_color_mode: albumThemeColorMode,
        theme_color_gradient: albumThemeColorGradient,
        theme_background_mode: albumThemeBackgroundMode,
        theme_background_gradient: albumThemeBackgroundGradient,
        visibility: codeProtected ? "code_protected" : "public",
        guest_access_code_enabled: codeProtected,
        guest_access_code_hash: codeProtected ? guestCodeHash : null,
        guest_access_code_hint: codeProtected ? "Código requerido" : null,
        status: "active",
        upload_enabled: uploadEnabled,
        gallery_enabled: true,
        expires_at: retentionEnd(albumEventDate, albumPlan),
        storage_expires_at: retentionEnd(albumEventDate, albumPlan),
      };

      const sessionSubscriptionId = typeof session.subscription === "string"
        ? session.subscription
        : session.subscription?.id;
      if (sessionSubscriptionId) {
        try {
          const subscription = await stripe.subscriptions.retrieve(
            sessionSubscriptionId,
          );
          await upsertSubscription(adminSupabase, {
            authUserId: user.id,
            subscription,
          });
        } catch (e) {
          console.error("subscription sync failed", String(e));
        }
      }

      const { data: insertedAlbum, error: insertedAlbumError } = await adminSupabase
        .from("albums")
        .insert(insertPayload)
        .select("id")
        .single();

      if (insertedAlbumError) throw insertedAlbumError;

      const albumId = insertedAlbum.id as string;

      if (moderationEnabled) {
        const { error: settingsError } = await adminSupabase
          .from("album_settings")
          .upsert(
            {
              album_id: albumId,
              moderation_enabled: true,
              auto_approve_uploads: false,
              auto_approve_notes: false,
            },
            { onConflict: "album_id" },
          );

        if (settingsError) {
          console.error("album_settings upsert failed", settingsError.message);
        }
      }

      await stripe.checkout.sessions.update(sessionId, {
        metadata: {
          ...(session.metadata ?? {}),
          album_id: albumId,
        },
      });

      return new Response(
        JSON.stringify({
          status: "paid",
          album_id: albumId,
          message: "Album created.",
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    return new Response(JSON.stringify({ error: "Unsupported mode" }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("stripe-checkout-myphotoqr failed", message);
    return new Response(JSON.stringify({ error: "checkout_unavailable" }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});

function slugify(value: string) {
  const cleaned = value
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9\s-]/g, "")
    .replace(/\s+/g, "-")
    .replace(/-+/g, "-");

  const suffix = Math.floor(Math.random() * 99999).toString().padStart(5, "0");
  return `${cleaned.length === 0 ? "album" : cleaned}-${suffix}`;
}

/** Plan period: N days after the event (or after purchase if no date). */
function retentionEnd(eventDate: string | null, plan: "basic" | "premium") {
  const parsed = eventDate ? new Date(`${eventDate}T23:59:59Z`) : null;
  const base = parsed && !Number.isNaN(parsed.getTime()) && parsed > new Date()
    ? parsed
    : new Date();
  const days = ALBUM_PLAN_RETENTION_DAYS[plan];
  return new Date(base.getTime() + days * 24 * 60 * 60 * 1000).toISOString();
}

function normalizeMode(value: string) {
  const normalized = value.toLowerCase().trim();
  return normalized === "gradient" ? "gradient" : "solid";
}

function safeJsonParse(raw: string) {
  const value = (raw ?? "").trim();
  if (!value) return null;
  try {
    return JSON.parse(value);
  } catch {
    return null;
  }
}
