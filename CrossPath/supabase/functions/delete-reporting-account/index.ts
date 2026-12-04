import { createClient } from "npm:@supabase/supabase-js@2";

const reply = (status: number, body: object) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
});
Deno.serve(async (req) => {
  if (req.method !== "POST") return reply(405, { success: false });
  const token = req.headers.get("Authorization")?.match(/^Bearer ([^\s]+)$/i)?.[1];
  if (!token) return reply(401, { success: false });
  try {
    const url = Deno.env.get("SUPABASE_URL");
    const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !key) return reply(503, { success: false });
    const admin = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data, error } = await admin.auth.getUser(token);
    if (error || !data.user) return reply(401, { success: false });
    if (data.user.is_anonymous !== true) return reply(403, { success: false });
    // No client-supplied user ID. Delete only the verified anonymous caller.
    const { error: deletionError } = await admin.auth.admin.deleteUser(data.user.id);
    if (deletionError) return reply(503, { success: false });
    return reply(200, { success: true });
  } catch {
    return reply(503, { success: false });
  }
});
