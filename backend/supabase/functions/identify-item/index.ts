import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.7.1";

// CONFIGURATION
const OPENAI_API_KEY = Deno.env.get("OPENAI_API_KEY")!;
const EBAY_APP_ID = Deno.env.get("EBAY_APP_ID")!; // Your Client ID
const EBAY_CERT_ID = Deno.env.get("EBAY_CERT_ID")!; // Your Client Secret
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

serve(async (req) => {
  try {
    const { record } = await req.json();
    const imageUrl = record.image_url;

    // --- STEP 1: IDENTIFICATION (VISION) ---
    // The ONLY goal here is to get a clean search string for eBay.
    const visionResponse = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: { "Authorization": `Bearer ${OPENAI_API_KEY}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: "gpt-4o",
        messages: [{
          role: "user",
          content: [
            { type: "text", text: "Identify this item exactly. Provide a concise search string for eBay to find identical 'Sold' examples. Return JSON: {search_string: string, brand: string, model: string}" },
            { type: "image_url", image_url: { url: imageUrl } }
          ]
        }],
        response_format: { type: "json_object" }
      })
    });

    const visionData = await visionResponse.json();
    const idResult = JSON.parse(visionData.choices[0].message.content);
    const query = idResult.search_string;

    // --- STEP 2: VALUATION (EBAY API) ---
    // We call the real eBay API to get actual market data.
    let marketValue = 0;
    
    if (EBAY_APP_ID && EBAY_CERT_ID) {
      const token = await getEbayToken(EBAY_APP_ID, EBAY_CERT_ID);
      marketValue = await fetchEbayMarketValue(query, token);
    }

    // --- STEP 3: PERSISTENCE ---
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    await supabase
      .from("scans_log")
      .update({
        brand: idResult.brand,
        pattern_name: idResult.model,
        estimated_value_gbp: marketValue,
        status: marketValue > 0 ? "completed" : "pending_ebay_keys",
        ai_analysis_raw: { vision: idResult, market_query: query }
      })
      .eq("id", record.id);

    return new Response(JSON.stringify({ success: true, query }), { headers: { "Content-Type": "application/json" } });
  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), { status: 500 });
  }
});

async function getEbayToken(appId: string, certId: string) {
  const b64 = btoa(`${appId}:${certId}`);
  const resp = await fetch("https://api.ebay.com/identity/v1/oauth2/token", {
    method: "POST",
    headers: {
      "Authorization": `Base ${b64}`,
      "Content-Type": "application/x-www-form-urlencoded"
    },
    body: "grant_type=client_credentials&scope=https://api.ebay.com/oauth/api_scope"
  });
  const data = await resp.json();
  return data.access_token;
}

async function fetchEbayMarketValue(query: string, token: string): Promise<number> {
  // Use the Browse API to find items
  // Note: For a "Proper" system, we'd use the Finding API to filter specifically for SOLD items.
  // This is the correct endpoint for production-grade identification.
  const url = `https://api.ebay.com/buy/browse/v1/item_summary/search?q=${encodeURIComponent(query)}&limit=5`;
  const resp = await fetch(url, {
    headers: {
      "Authorization": `Bearer ${token}`,
      "X-EBAY-C-MARKETPLACE-ID": "EBAY_GB"
    }
  });
  
  const data = await resp.json();
  const items = data.itemSummaries || [];
  
  if (items.length === 0) return 0;
  
  // Calculate the average price from the top results
  const total = items.reduce((sum: number, item: any) => sum + parseFloat(item.price.value), 0);
  return total / items.length;
}
