// supabase/functions/family-invite/index.ts
//
// Sends (or re-sends) the permanent family invitation email for one
// album_family_members row. Only the album owner with an active
// subscription can call it.

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { APP_BASE_URL, emailLayout, escapeHtml, sendEmail } from "../_shared/email.ts";
import { hasActiveSubscription } from "../_shared/subscription.ts";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ error: "Unauthorized" }, 401);

    // User-scoped client: RLS guarantees the caller owns the album.
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const admin = createClient(supabaseUrl, serviceRoleKey);

    const { data: { user } } = await userClient.auth.getUser();
    if (!user) return json({ error: "Unauthorized" }, 401);

    const { member_id: memberId } = await req.json();
    if (typeof memberId !== "string") {
      return json({ error: "member_id required" }, 400);
    }

    const { data: member, error } = await userClient
      .from("album_family_members")
      .select(
        "id, name, email, invite_count, albums(id, title, slug, guest_access_code_enabled, theme_emoji)",
      )
      .eq("id", memberId)
      .maybeSingle();
    if (error) throw error;
    if (!member) return json({ error: "not_found" }, 404);

    if (!(await hasActiveSubscription(admin, user.id))) {
      return json({ error: "subscription_required" }, 402);
    }

    // deno-lint-ignore no-explicit-any
    const album = (member as any).albums as {
      title: string;
      slug: string;
      guest_access_code_enabled: boolean;
      theme_emoji: string | null;
    };

    const { data: owner } = await admin
      .from("users")
      .select("full_name, email")
      .eq("auth_user_id", user.id)
      .maybeSingle();
    const ownerName = (owner?.full_name as string | null)?.trim() ||
      (user.user_metadata?.full_name as string | undefined)?.trim() ||
      (user.email ?? "").split("@")[0] ||
      "Your family";

    const albumUrl = `${APP_BASE_URL}/a/${album.slug}`;
    const uploadUrl = `${albumUrl}/upload`;
    const greeting = member.name ? `Hi ${escapeHtml(member.name)},` : "Hi,";

    const result = await sendEmail({
      to: member.email,
      subject: `${ownerName} invited you to "${album.title}"`,
      html: emailLayout({
        eyebrow: "Family invitation",
        title: `${album.theme_emoji ?? "📸"} ${album.title}`,
        body: `<p style="margin:0 0 12px">${greeting}</p>
<p style="margin:0 0 12px">${escapeHtml(ownerName)} added you to this family album. It is yours for good: open it any time to relive the memories, and add your own photos, videos and notes whenever you like.</p>
<p style="margin:0">Add memories: <a href="${escapeHtml(uploadUrl)}" style="color:#ffffff">${escapeHtml(uploadUrl)}</a></p>
${album.guest_access_code_enabled ? `<p style="margin:12px 0 0">This album is protected: ask ${escapeHtml(ownerName)} for the access code.</p>` : ""}`,
        ctaLabel: "Open the album",
        ctaUrl: albumUrl,
      }),
    });

    await admin
      .from("album_family_members")
      .update({
        invited_at: result.ok ? new Date().toISOString() : undefined,
        invite_count: (member.invite_count as number) + (result.ok ? 1 : 0),
        last_invite_error: result.ok ? null : result.error,
        updated_at: new Date().toISOString(),
      })
      .eq("id", member.id);

    if (!result.ok) return json({ error: result.error }, 502);
    return json({ sent: true });
  } catch (error) {
    console.error("family-invite failed", String(error));
    return json({ error: "invite_failed" }, 500);
  }
});
