// supabase/functions/stripe-webhook/index.ts
//
// Keeps public.subscriptions in sync with Stripe for the MyPhotoQR Forever
// subscription. Subscribe these events in the Stripe dashboard:
//   checkout.session.completed
//   customer.subscription.created
//   customer.subscription.updated
//   customer.subscription.deleted
//   invoice.paid
//   invoice.payment_failed

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import Stripe from "https://esm.sh/stripe@16.12.0?target=deno";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import {
  findAuthUserIdByCustomer,
  upsertSubscription,
} from "../_shared/subscription.ts";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!, {
  apiVersion: "2024-06-20",
});

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

serve(async (req) => {
  const signature = req.headers.get("stripe-signature");
  if (!signature) {
    return new Response("Missing Stripe signature", { status: 400 });
  }

  const body = await req.text();

  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(
      body,
      signature,
      Deno.env.get("STRIPE_WEBHOOK_SECRET")!,
    );
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    return new Response(`Webhook signature verification failed: ${message}`, {
      status: 400,
    });
  }

  // Idempotency: skip events we already processed successfully.
  const { data: seen } = await supabase
    .from("stripe_events")
    .select("processed")
    .eq("stripe_event_id", event.id)
    .maybeSingle();
  if (seen?.processed) return Response.json({ received: true, duplicate: true });

  if (!seen) {
    await supabase.from("stripe_events").insert({
      stripe_event_id: event.id,
      event_type: event.type,
      payload: event as unknown as Record<string, unknown>,
    });
  }

  try {
    await handleEvent(event);

    await supabase
      .from("stripe_events")
      .update({
        processed: true,
        processed_at: new Date().toISOString(),
        processing_error: null,
      })
      .eq("stripe_event_id", event.id);

    return Response.json({ received: true });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("stripe-webhook failed", event.type, message);

    await supabase
      .from("stripe_events")
      .update({ processing_error: message.slice(0, 1000) })
      .eq("stripe_event_id", event.id);

    // 500 makes Stripe retry the event later.
    return Response.json({ error: "webhook_failed" }, { status: 500 });
  }
});

async function handleEvent(event: Stripe.Event) {
  switch (event.type) {
    case "checkout.session.completed": {
      const session = event.data.object as Stripe.Checkout.Session;
      const subscriptionId = typeof session.subscription === "string"
        ? session.subscription
        : session.subscription?.id;
      const authUserId = session.metadata?.supabase_user_id ??
        session.client_reference_id;
      if (!subscriptionId || !authUserId) return;

      const subscription = await stripe.subscriptions.retrieve(subscriptionId);
      await upsertSubscription(supabase, { authUserId, subscription });
      return;
    }

    case "customer.subscription.created":
    case "customer.subscription.updated":
    case "customer.subscription.deleted": {
      const subscription = event.data.object as Stripe.Subscription;
      await syncSubscription(subscription);
      return;
    }

    case "invoice.paid":
    case "invoice.payment_failed": {
      const invoice = event.data.object as Stripe.Invoice;
      const subscriptionId = typeof invoice.subscription === "string"
        ? invoice.subscription
        : invoice.subscription?.id;
      if (!subscriptionId) return;

      const subscription = await stripe.subscriptions.retrieve(subscriptionId);
      await syncSubscription(subscription);
      return;
    }

    default:
      return;
  }
}

async function syncSubscription(subscription: Stripe.Subscription) {
  const customerId = typeof subscription.customer === "string"
    ? subscription.customer
    : subscription.customer.id;

  const authUserId = subscription.metadata?.supabase_user_id ??
    (await findAuthUserIdByCustomer(supabase, customerId));

  if (!authUserId) {
    // Not ours yet (e.g. checkout.session.completed will link it).
    console.warn("subscription without known user", subscription.id);
    return;
  }

  await upsertSubscription(supabase, { authUserId, subscription });
}
