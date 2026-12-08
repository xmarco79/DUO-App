import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "METHOD_NOT_ALLOWED" }, 405);

  const apiKey = Deno.env.get("PICSART_API_KEY");
  if (!apiKey) {
    return json({
      error: "AI_CUTOUT_NOT_CONFIGURED",
      message: "Add PICSART_API_KEY to Supabase Edge Function secrets.",
    }, 503);
  }

  try {
    const body = await req.json();
    const imageUrl = typeof body?.image_url === "string" ? body.image_url : "";
    if (!imageUrl) return json({ error: "IMAGE_URL_REQUIRED" }, 400);

    const parsed = new URL(imageUrl);
    const trustedStorageUrl = parsed.protocol === "https:" &&
      parsed.hostname.endsWith(".supabase.co") &&
      parsed.pathname.includes("/storage/v1/object/sign/ours-stickers/");
    if (!trustedStorageUrl) return json({ error: "UNTRUSTED_IMAGE_SOURCE" }, 400);

    const form = new FormData();
    form.set("image_url", imageUrl);
    form.set("output_type", "cutout");
    form.set("format", "PNG");
    form.set("scale", "fit");

    const upstream = await fetch("https://api.picsart.io/tools/1.0/removebg", {
      method: "POST",
      headers: { "accept": "application/json", "X-Picsart-API-Key": apiKey },
      body: form,
    });
    const payload = await upstream.json().catch(() => ({}));
    if (!upstream.ok) {
      console.error("Picsart removebg failed", upstream.status);
      return json({
        error: "AI_CUTOUT_PROVIDER_ERROR",
        provider_status: upstream.status,
        message: upstream.status === 402
          ? "Picsart API credits are unavailable."
          : "The background removal service could not process this image.",
      }, upstream.status === 429 ? 429 : 502);
    }

    const resultUrl = payload?.data?.url ?? payload?.url ?? payload?.result?.url;
    if (typeof resultUrl !== "string" || !resultUrl.startsWith("https://")) {
      return json({ error: "AI_CUTOUT_EMPTY_RESULT" }, 502);
    }
    return json({ url: resultUrl, format: "png", transparent: true });
  } catch (error) {
    console.error("ours-sticker-ai error", error);
    return json({ error: "AI_CUTOUT_FAILED" }, 500);
  }
});