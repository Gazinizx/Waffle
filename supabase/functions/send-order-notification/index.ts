import { createClient } from "npm:@supabase/supabase-js@2.120.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function pemToBytes(pem: string): Uint8Array {
  const body = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  const binary = atob(body);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

async function createGoogleAccessToken(serviceAccount: {
  client_email: string;
  private_key: string;
}) {
  const now = Math.floor(Date.now() / 1000);
  const encoder = new TextEncoder();
  const header = base64Url(encoder.encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claims = base64Url(encoder.encode(JSON.stringify({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })));
  const unsigned = header + "." + claims;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToBytes(serviceAccount.private_key.replace(/\\n/g, "\n")),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    encoder.encode(unsigned),
  ));
  const assertion = unsigned + "." + base64Url(signature);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const payload = await response.json();
  if (!response.ok || !payload.access_token) {
    throw new Error("Firebase OAuth token could not be obtained.");
  }
  return payload.access_token as string;
}

const statusText: Record<string, { title: string; body: string }> = {
  accepted: { title: "Siparişin onaylandı", body: "İşletme siparişini kabul etti." },
  rejected: { title: "Siparişin reddedildi", body: "İşletme siparişini kabul edemedi." },
  preparing: { title: "Siparişin hazırlanıyor", body: "Waffle keyfin için hazırlık başladı." },
  ready_for_pickup: { title: "Siparişin hazır", body: "Gel-al siparişini işletmeden teslim alabilirsin." },
  out_for_delivery: { title: "Siparişin yola çıktı", body: "Siparişin adresine doğru geliyor." },
  completed: { title: "Sipariş tamamlandı", body: "Afiyet olsun! İşletmeni 5 yıldız üzerinden değerlendirebilirsin." },
  cancelled: { title: "Sipariş iptal edildi", body: "Siparişin iptal edildi." },
};

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return jsonResponse({ error: "Unauthorized" }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const firebaseJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse({ error: "Supabase function environment is incomplete." }, 500);
  }
  if (!firebaseJson) {
    return jsonResponse({ error: "Firebase service account has not been configured." }, 503);
  }

  try {
    const token = authorization.slice("Bearer ".length);
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: "Bearer " + token } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser(token);
    if (userError || !userData.user) return jsonResponse({ error: "Unauthorized" }, 401);

    const { order_id, event } = await request.json();
    if (typeof order_id !== "string" || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(order_id) ||
        typeof event !== "string" || event.length > 32 ||
        (event !== "created" && !Object.prototype.hasOwnProperty.call(statusText, event))) {
      return jsonResponse({ error: "Invalid notification event or order identifier." }, 400);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: order, error: orderError } = await admin
      .from("orders")
      .select("id,order_number,customer_id,business_id,status")
      .eq("id", order_id)
      .single();
    if (orderError || !order) return jsonResponse({ error: "Order not found." }, 404);

    const { data: business, error: businessError } = await admin
      .from("businesses")
      .select("owner_id")
      .eq("id", order.business_id)
      .single();
    if (businessError || !business) return jsonResponse({ error: "Business not found." }, 404);

    const callerId = userData.user.id;
    const isCustomer = order.customer_id === callerId;
    let recipientIds: string[] = [];
    let notification: { title: string; body: string };

    if (event === "created") {
      if (!isCustomer || order.status !== "pending") return jsonResponse({ error: "Forbidden" }, 403);
      // Wafflecım has only customer and business-owner roles.
      recipientIds = [business.owner_id];
      notification = {
        title: "Yeni sipariş geldi",
        body: "#" + String(order.order_number) + " numaralı yeni siparişin var.",
      };
    } else {
      // Only the business owner may notify a customer about an order status change.
      if (business.owner_id !== callerId || event !== order.status) {
        return jsonResponse({ error: "Forbidden" }, 403);
      }
      recipientIds = [order.customer_id];
      notification = statusText[event];
    }

    const uniqueRecipients = [...new Set(recipientIds)];
    const { data: devices, error: devicesError } = await admin
      .from("device_tokens")
      .select("user_id,token")
      .in("user_id", uniqueRecipients);
    if (devicesError) throw new Error("Device tokens could not be loaded.");
    if (!devices?.length) return jsonResponse({ sent: 0, message: "No registered devices." });

    const serviceAccount = JSON.parse(firebaseJson);
    const accessToken = await createGoogleAccessToken(serviceAccount);
    const endpoint = "https://fcm.googleapis.com/v1/projects/" +
      encodeURIComponent(serviceAccount.project_id) + "/messages:send";

    const results = await Promise.all(devices.map(async (device) => {
      const response = await fetch(endpoint, {
        method: "POST",
        headers: {
          Authorization: "Bearer " + accessToken,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: device.token,
            notification,
            data: {
              order_id: order.id,
              order_number: String(order.order_number),
              status: order.status,
            },
            android: { priority: "HIGH" },
            apns: { payload: { aps: { sound: "default" } } },
          },
        }),
      });
      let payload: { error?: { code?: number; status?: string } } = {};
      try { payload = await response.json(); } catch { /* FCM may return an empty body. */ }
      // INVALID_ARGUMENT can describe a malformed message payload, not only a stale token.
      // Delete a token only when FCM explicitly identifies it as unregistered.
      const invalid = payload.error?.status === "UNREGISTERED";
      if (invalid) {
        const { error: deleteError } = await admin.from("device_tokens")
          .delete().eq("user_id", device.user_id).eq("token", device.token);
        if (deleteError) console.error("Invalid device token cleanup failed.");
      }
      return { ok: response.ok, invalid };
    }));

    const sent = results.filter((result) => result.ok).length;
    const invalidRemoved = results.filter((result) => result.invalid).length;
    const failed = results.length - sent;
    return jsonResponse({
      sent,
      attempted: results.length,
      failed,
      invalidRemoved,
      message: sent === 0 ? "No notifications were accepted by Firebase." : undefined,
    });
  } catch (error) {
    console.error("send-order-notification failed", error);
    return jsonResponse({ error: "Notification delivery failed." }, 500);
  }
});
