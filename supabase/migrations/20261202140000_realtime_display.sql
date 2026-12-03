-- Live display (slideshow): stream new photos, videos and notes in real time.
-- Idempotent: safe to run more than once.

-- 1. Publish inserts/updates of media and notes to Supabase Realtime.
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'media_uploads'
  ) then
    alter publication supabase_realtime add table public.media_uploads;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notes'
  ) then
    alter publication supabase_realtime add table public.notes;
  end if;
end $$;

-- Full row on UPDATE/DELETE so filtered listeners (album_id = X) also see
-- hides, approvals and deletions.
alter table public.media_uploads replica identity full;
alter table public.notes replica identity full;

-- 2. Tighten helper functions: new functions are executable by PUBLIC by
--    default; keep them for signed-in users only.
revoke execute on function public.current_app_user_id() from public, anon;
revoke execute on function public.has_active_subscription() from public, anon;
revoke execute on function public.is_album_owner(uuid) from public, anon;
revoke execute on function public.is_album_slug_available(text, uuid) from public, anon;
grant execute on function public.current_app_user_id() to authenticated;
grant execute on function public.has_active_subscription() to authenticated;
grant execute on function public.is_album_owner(uuid) to authenticated;
grant execute on function public.is_album_slug_available(text, uuid) to authenticated;
