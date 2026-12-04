// Supabase Edge Function: delete-account
// Deploy with: supabase functions deploy delete-account
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

Deno.serve(async (req) => {
  const authHeader = req.headers.get('Authorization');
  if (!authHeader) {
    return new Response(JSON.stringify({ error: 'Missing Authorization header' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const {
    data: { user },
    error: userError,
  } = await userClient.auth.getUser();

  if (userError || !user) {
    return new Response(JSON.stringify({ error: 'Unauthorized' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey);

  // Clean up all user files in the `memories` storage bucket.
  const { data: folders } = await admin.storage.from('memories').list(user.id);
  if (folders && folders.length > 0) {
    const pathsToDelete: string[] = [];
    for (const item of folders) {
      if (item.id) {
        pathsToDelete.push(`${user.id}/${item.name}`);
      } else {
        const { data: nested } = await admin.storage
          .from('memories')
          .list(`${user.id}/${item.name}`);
        for (const f of nested ?? []) {
          pathsToDelete.push(`${user.id}/${item.name}/${f.name}`);
        }
      }
    }
    if (pathsToDelete.length > 0) {
      await admin.storage.from('memories').remove(pathsToDelete);
    }
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(user.id);
  if (deleteError) {
    return new Response(JSON.stringify({ error: deleteError.message }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  return new Response(JSON.stringify({ ok: true }), {
    status: 200,
    headers: { 'Content-Type': 'application/json' },
  });
});
