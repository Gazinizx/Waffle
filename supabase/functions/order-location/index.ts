import { createClient } from "npm:@supabase/supabase-js@2.120.0";

const htmlHeaders = {
  "Content-Type": "text/html; charset=utf-8",
  "Cache-Control": "no-store, no-cache, must-revalidate",
  "Referrer-Policy": "no-referrer",
  "X-Content-Type-Options": "nosniff",
};

function page(message: string, status: number) {
  return new Response(
    `<!doctype html><html lang="tr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Wafflecım teslimat konumu</title><body style="font-family:system-ui;background:#fff8f0;color:#30243b;display:grid;place-items:center;min-height:90vh;margin:0;padding:24px"><main style="max-width:420px;text-align:center;background:white;border-radius:24px;padding:28px;box-shadow:0 12px 40px #30243b18"><h2>Wafflecım</h2><p>${message}</p></main></body></html>`,
    { status, headers: htmlHeaders },
  );
}

Deno.serve(async (request: Request) => {
  if (request.method !== "GET") return page("Bu bağlantı yalnızca konum görüntülemek için kullanılır.", 405);

  const token = new URL(request.url).searchParams.get("token");
  if (!token || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(token)) {
    return page("Teslimat bağlantısı geçersiz.", 400);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) return page("Konum hizmeti şu anda kullanılamıyor.", 503);

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: order, error } = await admin
    .from("orders")
    .select("status,fulfillment_type,delivery_latitude,delivery_longitude")
    .eq("delivery_location_token", token)
    .maybeSingle();

  if (error) {
    console.error("delivery location lookup failed", error);
    return page("Konum bilgisi şu anda alınamıyor.", 503);
  }
  if (!order || order.fulfillment_type !== "delivery") {
    return page("Teslimat bağlantısı bulunamadı veya geçersiz.", 404);
  }
  if (["completed", "cancelled", "rejected"].includes(order.status)) {
    return page("Bu siparişin teslimat süreci tamamlandı. Adres bağlantısı kapatıldı.", 410);
  }
  if (order.delivery_latitude == null || order.delivery_longitude == null) {
    return page("Bu sipariş için kayıtlı harita konumu bulunamadı.", 404);
  }
  const latitude = Number(order.delivery_latitude);
  const longitude = Number(order.delivery_longitude);
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
    return page("Bu sipariş için kayıtlı harita konumu bulunamadı.", 404);
  }

  const destination = new URL("https://www.google.com/maps/search/");
  destination.searchParams.set("api", "1");
  destination.searchParams.set("query", `${latitude},${longitude}`);
  return new Response(null, {
    status: 302,
    headers: {
      Location: destination.toString(),
      "Cache-Control": "no-store, no-cache, must-revalidate",
      "Referrer-Policy": "no-referrer",
    },
  });
});
