// Transactional email via Resend (https://resend.com).
// Secrets: RESEND_API_KEY and EMAIL_FROM (e.g. "MyPhotoQR <hello@myphotoqr.com>").

export const APP_BASE_URL = Deno.env.get("APP_PUBLIC_BASE_URL") ??
  "https://app.myphotoqr.com";

export type SendResult = { ok: true } | { ok: false; error: string };

export async function sendEmail({
  to,
  subject,
  html,
}: {
  to: string;
  subject: string;
  html: string;
}): Promise<SendResult> {
  const apiKey = Deno.env.get("RESEND_API_KEY");
  const from = Deno.env.get("EMAIL_FROM");
  if (!apiKey || !from) {
    return { ok: false, error: "email_not_configured" };
  }

  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ from, to: [to], subject, html }),
  });

  if (!res.ok) {
    const text = await res.text();
    return { ok: false, error: `resend_${res.status}: ${text.slice(0, 300)}` };
  }
  return { ok: true };
}

export function escapeHtml(value: string) {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

/** Simple, email-client-safe layout in the MyPhotoQR card style. */
export function emailLayout({
  eyebrow,
  title,
  body,
  ctaLabel,
  ctaUrl,
  accent = "#2456F5",
  photos = [],
}: {
  eyebrow: string;
  title: string;
  body: string;
  ctaLabel: string;
  ctaUrl: string;
  accent?: string;
  photos?: string[];
}) {
  const photoCells = photos.slice(0, 6).map((url) =>
    `<td style="padding:4px" width="33%"><img src="${escapeHtml(url)}" width="100%" style="display:block;border-radius:14px;object-fit:cover;height:150px" alt=""></td>`
  );
  const photoRows: string[] = [];
  for (let i = 0; i < photoCells.length; i += 3) {
    photoRows.push(`<tr>${photoCells.slice(i, i + 3).join("")}</tr>`);
  }

  return `<!doctype html>
<html><body style="margin:0;background:#F3F3F3;font-family:Helvetica,Arial,sans-serif;color:#111111">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#F3F3F3;padding:32px 12px">
<tr><td align="center">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px">
<tr><td style="padding:0 4px 18px">
<span style="display:inline-block;background:#E6E6E8;border-radius:8px;padding:8px 12px;font-size:13px;font-weight:600">
<span style="display:inline-block;width:8px;height:8px;background:#5B4CF0;border-radius:2px;margin-right:8px"></span>${escapeHtml(eyebrow)}</span>
</td></tr>
<tr><td style="background:${accent};border-radius:24px;padding:32px 28px;color:#ffffff">
<h1 style="margin:0 0 14px;font-size:32px;line-height:1.15;font-weight:500;letter-spacing:-0.5px">${escapeHtml(title)}</h1>
<div style="font-size:16px;line-height:1.55;opacity:.92">${body}</div>
${photoRows.length ? `<table role="presentation" width="100%" style="margin-top:20px">${photoRows.join("")}</table>` : ""}
<p style="margin:26px 0 0"><a href="${escapeHtml(ctaUrl)}" style="display:inline-block;background:#ffffff;color:${accent};text-decoration:none;font-weight:700;padding:14px 22px;border-radius:10px">${escapeHtml(ctaLabel)} &rarr;</a></p>
</td></tr>
<tr><td style="padding:18px 6px;font-size:12px;color:#77777f;line-height:1.5">
Sent by MyPhotoQR. You receive this because the album owner added you to their family album.
</td></tr>
</table></td></tr></table></body></html>`;
}
