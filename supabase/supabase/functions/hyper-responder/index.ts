/**
 * push-on-notification — POST from pg_net trigger on api.notifications INSERT.
 *
 * Reads all active device tokens from api.device_tokens for the target user,
 * sends APNs to each (respecting sandbox vs production per token), and
 * auto-deactivates tokens that APNs rejects with BadDeviceToken / Unregistered.
 *
 * Secrets (Dashboard → Edge Functions → Secrets):
 *   APNS_TEAM_ID, APNS_KEY_ID, APNS_PRIVATE_KEY (.p8 PEM)
 *   APNS_BUNDLE_ID (default Me.Fezer)
 *   WEBHOOK_SECRET (must match Authorization: Bearer from pg_net trigger)
 *
 * Auto-provided: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY
 *
 * Deploy: supabase functions deploy push-on-notification --no-verify-jwt --project-ref bpnwodgubpmhhkpoygip
 */

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { SignJWT, importPKCS8 } from "npm:jose@5";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

type NotificationRow = {
  id: string;
  user_id: string;
  title: string;
  message: string;
  type: string;
  related_id?: string | null;
};

type DeviceToken = {
  id: string;
  token: string;
  environment: "sandbox" | "production";
};

function getEnv(name: string, fallback?: string): string {
  const v = Deno.env.get(name) ?? fallback;
  if (!v) throw new Error(`Missing env: ${name}`);
  return v;
}

function asString(v: unknown): string | undefined {
  if (typeof v === "string") return v;
  if (typeof v === "number") return String(v);
  return undefined;
}

function extractRecord(body: Record<string, unknown>): NotificationRow | null {
  const raw =
    body.record ??
    (body.payload as Record<string, unknown> | undefined)?.record ??
    body;
  if (!raw || typeof raw !== "object") return null;
  const o = raw as Record<string, unknown>;
  const user_id = asString(o.user_id);
  const title = asString(o.title);
  const message = asString(o.message) ?? "";
  const type = asString(o.type) ?? "notification";
  const id = asString(o.id) ?? "";
  const related_id =
    o.related_id === null || o.related_id === undefined
      ? null
      : asString(o.related_id) ?? null;
  if (!user_id || !title) return null;
  return { id, user_id, title, message, type, related_id };
}

let cachedJwt: { token: string; expiresAt: number } | null = null;

function normalizePem(raw: string): string {
  // Replace literal \n with real newlines
  let pem = raw.replace(/\\n/g, "\n");

  // If it already has PEM headers, just ensure whitespace is clean
  if (pem.includes("BEGIN PRIVATE KEY")) {
    return pem.trim();
  }

  // Raw base64 content only — wrap with PKCS#8 headers
  const b64 = pem.replace(/[\s\r\n]+/g, "");
  const lines: string[] = ["-----BEGIN PRIVATE KEY-----"];
  for (let i = 0; i < b64.length; i += 64) {
    lines.push(b64.slice(i, i + 64));
  }
  lines.push("-----END PRIVATE KEY-----");
  return lines.join("\n");
}

async function apnsAuthJwt(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedJwt && cachedJwt.expiresAt > now + 60) return cachedJwt.token;

  const teamId = getEnv("APNS_TEAM_ID");
  const keyId = getEnv("APNS_KEY_ID");
  const pem = normalizePem(getEnv("APNS_PRIVATE_KEY"));
  const key = await importPKCS8(pem, "ES256");
  const token = await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: keyId })
    .setIssuer(teamId)
    .setIssuedAt(now)
    .setExpirationTime(now + 3500)
    .sign(key);

  cachedJwt = { token, expiresAt: now + 3500 };
  return token;
}

async function sendApns(
  deviceTokenHex: string,
  title: string,
  bodyText: string,
  bundleId: string,
  sandbox: boolean,
  extra: Record<string, unknown>
): Promise<{ status: number; body: string }> {
  const host = sandbox
    ? "api.sandbox.push.apple.com"
    : "api.push.apple.com";
  const url = `https://${host}/3/device/${deviceTokenHex}`;
  const jwt = await apnsAuthJwt();
  const payload = {
    aps: {
      alert: { title, body: bodyText || " " },
      sound: "default",
      "mutable-content": 1,
    },
    fezer: extra,
  };
  const res = await fetch(url, {
    method: "POST",
    headers: {
      authorization: `bearer ${jwt}`,
      "apns-topic": bundleId,
      "apns-push-type": "alert",
      "apns-priority": "10",
      "apns-expiration": "0",
      "content-type": "application/json",
    },
    body: JSON.stringify(payload),
  });
  const body = await res.text();
  return { status: res.status, body };
}

const APNS_TERMINAL_ERRORS = new Set([
  "BadDeviceToken",
  "Unregistered",
  "DeviceTokenNotForTopic",
  "TopicDisallowed",
]);

Deno.serve(async (req) => {
  try {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const secret = Deno.env.get("WEBHOOK_SECRET");
  const authHeader =
    req.headers.get("Authorization") ??
    req.headers.get("authorization") ??
    "";
  const bearer = authHeader.startsWith("Bearer ")
    ? authHeader.slice(7)
    : "";
  if (!secret || bearer !== secret) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  if (req.method !== "POST") {
    return new Response("Method Not Allowed", {
      status: 405,
      headers: corsHeaders,
    });
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return new Response(JSON.stringify({ error: "Invalid JSON" }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const record = extractRecord(body);
  if (!record) {
    return new Response(
      JSON.stringify({ ok: true, skipped: "no user_id or title" }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) {
    return new Response(
      JSON.stringify({ error: "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  const supabase = createClient(supabaseUrl, serviceKey, {
    db: { schema: "api" },
  });
  const supabaseAuth = createClient(supabaseUrl, serviceKey);

  let deviceTokens: DeviceToken[] = [];

  // Fetch all active device tokens for this user
  try {
    const { data: tokens, error: tokErr } = await supabase
      .from("device_tokens")
      .select("id, token, environment")
      .eq("user_id", record.user_id)
      .eq("is_active", true);

    if (tokErr) {
      console.error("device_tokens query", tokErr.message);
    } else {
      deviceTokens = (tokens as DeviceToken[]) ?? [];
    }
  } catch (e) {
    console.error("device_tokens query exception", e);
  }

  // Fallback: check user_metadata for legacy single-token path
  if (deviceTokens.length === 0) {
    try {
      const { data: userData } = await supabaseAuth.auth.admin.getUserById(
        record.user_id
      );
      const meta = userData?.user?.user_metadata as
        | Record<string, unknown>
        | undefined;
      const legacyToken =
        typeof meta?.apns_device_token === "string"
          ? meta.apns_device_token
          : "";
      if (legacyToken.length >= 20) {
        deviceTokens = [
          { id: "legacy", token: legacyToken, environment: "production" },
        ];
      }
    } catch (e) {
      console.error("user_metadata fallback error", e);
    }
  }

  if (deviceTokens.length === 0) {
    return new Response(
      JSON.stringify({ ok: true, skipped: "no device tokens" }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  const bundleId = Deno.env.get("APNS_BUNDLE_ID") ?? "Me.Fezer";
  const extra = {
    type: record.type,
    related_id: record.related_id ?? null,
    notification_id: record.id || null,
  };

  const results: Array<{
    token_id: string;
    status: number;
    error?: string;
  }> = [];
  const tokensToDeactivate: string[] = [];

  for (const dt of deviceTokens) {
    const sandbox = dt.environment === "sandbox";
    const res = await sendApns(
      dt.token,
      record.title,
      record.message,
      bundleId,
      sandbox,
      extra
    );

    results.push({ token_id: dt.id, status: res.status });

    if (!String(res.status).startsWith("2")) {
      console.error(`APNs ${res.status} for token ${dt.id}: ${res.body}`);
      try {
        const err = JSON.parse(res.body);
        if (APNS_TERMINAL_ERRORS.has(err.reason) && dt.id !== "legacy") {
          tokensToDeactivate.push(dt.id);
        }
      } catch { /* non-JSON error body */ }
    } else {
      if (dt.id !== "legacy") {
        await supabase
          .from("device_tokens")
          .update({ last_used_at: new Date().toISOString() })
          .eq("id", dt.id);
      }
    }
  }

  // Deactivate tokens that APNs permanently rejected
  if (tokensToDeactivate.length > 0) {
    await supabase
      .from("device_tokens")
      .update({ is_active: false })
      .in("id", tokensToDeactivate);
    console.log(`Deactivated ${tokensToDeactivate.length} stale token(s)`);
  }

  const allOk = results.every((r) => r.status >= 200 && r.status < 300);
  return new Response(
    JSON.stringify({
      ok: allOk,
      sent: results.length,
      deactivated: tokensToDeactivate.length,
    }),
    {
      status: allOk ? 200 : 207,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    }
  );

  } catch (err) {
    console.error("Unhandled error in push-on-notification:", err);
    return new Response(
      JSON.stringify({ ok: false, error: String(err), stack: (err as Error)?.stack }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
