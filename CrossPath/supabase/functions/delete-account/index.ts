import { createClient } from 'npm:@supabase/supabase-js@2';
Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response(null, { status: 405 });
  const token = req.headers.get('Authorization')?.match(/^Bearer (.+)$/i)?.[1];
  if (!token) return new Response(null, { status: 401 });
  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {auth:{persistSession:false,autoRefreshToken:false}});
  const {data:{user},error} = await admin.auth.getUser(token);
  if (error || !user) return new Response(null,{status:401});
  const {error: deletionError} = await admin.auth.admin.deleteUser(user.id);
  if (deletionError) return new Response(null,{status:500});
  return Response.json({deleted:true});
});
