-- Phase 4A: private account/profile foundation. No public discovery yet.
begin;
create table public.crosspath_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade default auth.uid(),
  display_name text not null check (char_length(btrim(display_name)) between 1 and 80),
  profession text not null default '' check (char_length(profession) <= 120),
  bio text not null default '' check (char_length(bio) <= 500),
  interests text[] not null default '{}' check (cardinality(interests) <= 30 and octet_length(interests::text) <= 4096),
  updated_at timestamptz not null default now()
);
alter table public.crosspath_profiles enable row level security;
revoke all on public.crosspath_profiles from public, anon, authenticated;
grant select, insert, update, delete on public.crosspath_profiles to authenticated;
create policy profile_read on public.crosspath_profiles for select to authenticated using ((select auth.uid()) = user_id);
create policy profile_insert on public.crosspath_profiles for insert to authenticated with check ((select auth.uid()) = user_id);
create policy profile_update on public.crosspath_profiles for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy profile_delete on public.crosspath_profiles for delete to authenticated using ((select auth.uid()) = user_id);
create function public.crosspath_touch_profile() returns trigger language plpgsql set search_path = '' as $$ begin new.updated_at := now(); return new; end; $$;
create trigger crosspath_profile_updated before update on public.crosspath_profiles for each row execute function public.crosspath_touch_profile();
commit;
