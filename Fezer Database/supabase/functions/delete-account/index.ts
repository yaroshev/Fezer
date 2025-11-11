import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

serve(async (req) => {
  // CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Allow-Headers":
          "authorization, x-client-info, apikey, content-type",
      },
    })
  }

  try {
    const url = Deno.env.get("SUPABASE_URL")!
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    const supabase = createClient(url, serviceKey)

    // Validate user from bearer token
    const authHeader = req.headers.get("Authorization") ?? ""
    const token = authHeader.replace("Bearer ", "")
    if (!token) {
      return new Response(JSON.stringify({ error: "Missing token" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      })
    }

    const { data: auth, error: authErr } = await supabase.auth.getUser(token)
    if (authErr || !auth?.user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      })
    }
    const uid = auth.user.id

    // Delete application data via DB RPC (must exist; be SECURITY DEFINER)
    const { error: rpcErr } = await supabase.rpc("delete_user_cascade", { uid })
    if (rpcErr) {
      console.error("RPC delete_user_cascade failed:", rpcErr)
      return new Response(JSON.stringify({ error: rpcErr.message }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      })
    }

    // Remove auth user (requires service role)
    const { error: adminErr } = await supabase.auth.admin.deleteUser(uid)
    if (adminErr) {
      console.error("Admin deleteUser failed:", adminErr)
      return new Response(JSON.stringify({ error: adminErr.message }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      })
    }

    return new Response(JSON.stringify({ status: "ok", userId: uid }), {
      status: 200,
      headers: {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
      },
    })
  } catch (e) {
    console.error("delete-account unexpected error:", e)
    return new Response(JSON.stringify({ error: "Server error" }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    })
  }
})


