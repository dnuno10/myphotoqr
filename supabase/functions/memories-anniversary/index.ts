// supabase/functions/memories-anniversary/index.ts
//
// Daily job (pg_cron, see supabase/sql/schedule_anniversary_emails.sql).
// Emails the album owner and its family members on each anniversary of the
// event, with a few highlights. Subscription only; one email per album/year.

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { APP_BASE_URL, emailLayout, escapeHtml, sendEmail } from "../_shared/email.ts";

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

const ACCENTS = ["#2456F5", "#5EC47E", "#E08832", "#474542", "#77CC3E"];

serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || req.headers.get("x-cron-secret") !== secret) {
    return new Response("Unauthorized", { status: 401 });
  }

  // Optional override for testing: {"date": "2027-06-14"}
  let day = new Date().toISOString().slice(0, 10);
  try {
    const body = await req.json();
    if (typeof body?.date === "string" && /^\d{4}-\d{2}-\d{2}$/.test(body.date)) {
      day = body.date;
    }
  } catch {
    // empty body
  }

  const { data: albums, error } = await admin.rpc(
    "albums_with_anniversary_on",
    { p_day: day },
  );
  if (error) {
    console.error("anniversary lookup failed", error.message);
    return Response.json({ error: "lookup_failed" }, { status: 500 });
  }

  const year = Number(day.slice(0, 4));
  const report: Record<string, number> = {};

  for (const [index, album] of (albums ?? []).entries()) {
    try {
      const { data: photos } = await admin
        .from("media_uploads")
        .select("file_url, thumbnail_url")
        .eq("album_id", album.album_id)
        .eq("type", "photo")
        .eq("status", "approved")
        .eq("is_hidden", false)
        .is("deleted_at", null)
        .order("is_featured", { ascending: false })
        .order("created_at", { ascending: true })
        .limit(6);

      const { data: family } = await admin
        .from("album_family_members")
        .select("email, name")
        .eq("album_id", album.album_id);

      const recipients = new Map<string, { name: string | null; owner: boolean }>();
      recipients.set(String(album.owner_email).toLowerCase(), {
        name: album.owner_name,
        owner: true,
      });
      for (const m of family ?? []) {
        const email = String(m.email).toLowerCase();
        if (!recipients.has(email)) {
          recipients.set(email, { name: m.name, owner: false });
        }
      }

      const years = album.years as number;
      const albumUrl = `${APP_BASE_URL}/a/${album.slug}`;
      const photoUrls = (photos ?? []).map((p) =>
        (p.thumbnail_url as string | null) ?? (p.file_url as string)
      );

      let sent = 0;
      for (const [email, info] of recipients) {
        const greeting = info.name ? `Hi ${escapeHtml(info.name)},` : "Hi,";
        const result = await sendEmail({
          to: email,
          subject: `${years} ${years === 1 ? "year" : "years"} ago today: ${album.title}`,
          html: emailLayout({
            eyebrow: "On this day",
            accent: ACCENTS[index % ACCENTS.length],
            title: `${album.theme_emoji ?? "📸"} ${years} ${years === 1 ? "year" : "years"} of ${album.title}`,
            body: `<p style="margin:0 0 12px">${greeting}</p>
<p style="margin:0">Today is the anniversary of <b>${escapeHtml(album.title)}</b>. Here are a few memories from that day. Open the album to relive them${info.owner ? ", see your yearly recap" : ""} and add new ones.</p>`,
            photos: photoUrls,
            ctaLabel: info.owner ? "See your memories" : "Open the album",
            ctaUrl: info.owner ? `${APP_BASE_URL}/memories?year=${year}` : albumUrl,
          }),
        });
        if (result.ok) sent++;
        else console.error("anniversary email failed", email, result.error);
      }

      if (sent > 0) {
        await admin.from("anniversary_email_log").insert({
          album_id: album.album_id,
          anniversary_year: year,
          recipients: sent,
        });
      }
      report[album.album_id] = sent;
    } catch (e) {
      console.error("anniversary album failed", album.album_id, String(e));
    }
  }

  return Response.json({ day, albums: (albums ?? []).length, report });
});
