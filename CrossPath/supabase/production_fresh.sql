begin;
-- 202612030001_accounts.sql
-- Phase 4A: private account/profile foundation. No public discovery yet.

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

-- 202612030002_cloud.sql

create table public.crosspath_devices (
 user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
 device_id uuid not null,
 primary key(user_id,device_id)
);
create table public.crosspath_presence (
 user_id uuid not null default auth.uid(), device_id uuid not null,
 expires_at timestamptz not null,
 primary key(user_id,device_id),
 foreign key(user_id,device_id) references public.crosspath_devices on delete cascade
);
create table public.crosspath_blocks (
 user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
 blocked_id uuid not null references auth.users(id) on delete cascade,
 primary key(user_id,blocked_id), check(user_id <> blocked_id)
);
create table public.crosspath_privacy (
 user_id uuid primary key references auth.users(id) on delete cascade default auth.uid(),
 presence_enabled boolean not null default false
);
do $$ declare t text; begin
 foreach t in array array['crosspath_devices','crosspath_presence','crosspath_blocks','crosspath_privacy'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from public, anon, authenticated',t);
 execute format('grant select, insert, update, delete on public.%I to authenticated',t);
 execute format('create policy own_rows on public.%I for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))',t);
 end loop;
end $$;
revoke insert, update on public.crosspath_presence from authenticated;
create function public.crosspath_heartbeat(p_device uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if not exists(select 1 from public.crosspath_privacy where user_id=auth.uid() and presence_enabled) then raise exception 'Presence disabled'; end if;
 insert into public.crosspath_presence(user_id,device_id,expires_at) values(auth.uid(),p_device,now()+interval '90 seconds') on conflict(user_id,device_id) do update set expires_at=excluded.expires_at;
end $$;
revoke all on function public.crosspath_heartbeat(uuid) from public, anon, authenticated;
grant execute on function public.crosspath_heartbeat(uuid) to authenticated;
create function public.crosspath_clear_presence() returns trigger language plpgsql security definer set search_path = '' as $$ begin
 if tg_op = 'DELETE' then delete from public.crosspath_presence where user_id=old.user_id; return old; end if;
 if not new.presence_enabled then delete from public.crosspath_presence where user_id=new.user_id; end if; return new;
end $$;
create trigger clear_presence after update or delete on public.crosspath_privacy for each row execute function public.crosspath_clear_presence();

-- 202612030003_geo.sql

create schema if not exists extensions;
create extension if not exists postgis with schema extensions;
-- Requires PostGIS installed in extensions; otherwise adapt qualified names.
create table public.crosspath_geo (
 user_id uuid primary key references auth.users(id) on delete cascade,
 point extensions.geography(Point,4326) not null,
 expires_at timestamptz not null
);
create index crosspath_geo_point_idx on public.crosspath_geo using gist(point);
alter table public.crosspath_geo enable row level security;
revoke all on public.crosspath_geo from public, anon, authenticated;
create function public.crosspath_geo_publish(p_lat double precision,p_lon double precision) returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(select 1 from public.crosspath_profiles where user_id=auth.uid()) then raise exception 'Profile required'; end if;
 if p_lat is null or p_lon is null or not (p_lat between -90 and 90 and p_lon between -180 and 180) then raise exception 'Invalid location'; end if;
 -- Round to roughly 1 km latitude resolution before storing.
 insert into public.crosspath_geo values(auth.uid(),extensions.st_setsrid(extensions.st_makepoint(round(p_lon::numeric,2)::double precision,round(p_lat::numeric,2)::double precision),4326)::extensions.geography,now()+interval '90 seconds') on conflict(user_id) do update set point=excluded.point,expires_at=excluded.expires_at;
end $$;
create function public.crosspath_geo_stop() returns void language sql security definer set search_path='' as $$ delete from public.crosspath_geo where user_id=auth.uid(); $$;
create function public.crosspath_geo_search(p_radius integer) returns table(user_id uuid,display_name text,profession text,bio text,interests text[]) language sql security definer set search_path='' as $$
 select p.user_id,p.display_name,p.profession,p.bio,p.interests from public.crosspath_geo me join public.crosspath_geo g on g.user_id<>me.user_id join public.crosspath_profiles p on p.user_id=g.user_id
 where me.user_id=auth.uid() and me.expires_at>now() and g.expires_at>now() and p_radius between 1 and 25 and extensions.st_dwithin(me.point,g.point,p_radius*1000.0) and not exists(select 1 from public.crosspath_blocks b where (b.user_id=me.user_id and b.blocked_id=g.user_id) or (b.user_id=g.user_id and b.blocked_id=me.user_id)) order by p.user_id limit 100;
$$;
revoke all on function public.crosspath_geo_publish(double precision,double precision),public.crosspath_geo_stop(),public.crosspath_geo_search(integer) from public,anon,authenticated;
grant execute on function public.crosspath_geo_publish(double precision,double precision),public.crosspath_geo_stop(),public.crosspath_geo_search(integer) to authenticated;

-- 202612030004_connections.sql

create table public.crosspath_connections (
 id uuid primary key default gen_random_uuid(), sender uuid not null references auth.users on delete cascade, recipient uuid not null references auth.users on delete cascade,
 status text not null default 'pending' check(status in ('pending','accepted','declined','cancelled')),
 created_at timestamptz not null default now(), check(sender<>recipient)
);
create unique index crosspath_connection_pair on public.crosspath_connections(least(sender,recipient),greatest(sender,recipient)) where status in ('pending','accepted');
create table public.crosspath_messages (
 id uuid primary key, connection_id uuid not null references public.crosspath_connections on delete cascade, sender uuid not null references auth.users on delete cascade,
 body text not null check(char_length(btrim(body)) between 1 and 2000), created_at timestamptz not null default now()
);
create index crosspath_message_order on public.crosspath_messages(connection_id,created_at,id);
alter table public.crosspath_connections enable row level security;
alter table public.crosspath_messages enable row level security;
revoke all on public.crosspath_connections,public.crosspath_messages from public,anon,authenticated;
grant select on public.crosspath_connections,public.crosspath_messages to authenticated;
create function public.crosspath_can_contact(a uuid,b uuid) returns boolean language sql stable security definer set search_path='' as $$ select auth.uid() in (a,b) and not exists(select 1 from public.crosspath_blocks where (user_id=a and blocked_id=b) or (user_id=b and blocked_id=a)) $$;
revoke all on function public.crosspath_can_contact(uuid,uuid) from public,anon,authenticated;
grant execute on function public.crosspath_can_contact(uuid,uuid) to authenticated;
create policy connection_read on public.crosspath_connections for select to authenticated using (auth.uid() in (sender,recipient) and public.crosspath_can_contact(sender,recipient));
create policy message_read on public.crosspath_messages for select to authenticated using (exists(select 1 from public.crosspath_connections c where c.id=connection_id and c.status='accepted'));
create function public.crosspath_request(p_recipient uuid) returns uuid language plpgsql security definer set search_path='' as $$ declare u uuid:=auth.uid(); r uuid; begin
 if u is null or p_recipient is null or u=p_recipient or not public.crosspath_can_contact(u,p_recipient) then raise exception 'Request unavailable'; end if;
 if not exists(select 1 from public.crosspath_profiles where user_id=p_recipient) then raise exception 'Request unavailable'; end if;
 if (select count(*) from public.crosspath_connections where sender=u and created_at>now()-interval '1 hour')>=20 then raise exception 'Request limit reached'; end if;
 insert into public.crosspath_connections(sender,recipient) values(u,p_recipient) returning id into r; return r;
end $$;
create function public.crosspath_respond(p_id uuid,p_status text) returns void language plpgsql security definer set search_path='' as $$ begin
 update public.crosspath_connections set status=p_status where id=p_id and status='pending' and public.crosspath_can_contact(sender,recipient) and ((recipient=auth.uid() and p_status in ('accepted','declined')) or (sender=auth.uid() and p_status='cancelled'));
 if not found then raise exception 'Request unavailable'; end if;
end $$;
create function public.crosspath_send(p_connection uuid,p_id uuid,p_body text) returns void language plpgsql security definer set search_path='' as $$ declare c public.crosspath_connections; begin
 select * into c from public.crosspath_connections where id=p_connection and status='accepted' for update;
 if not found or auth.uid() is null or not public.crosspath_can_contact(c.sender,c.recipient) then raise exception 'Conversation unavailable'; end if;
 if (select count(*) from public.crosspath_messages where sender=auth.uid() and created_at>now()-interval '1 minute')>=60 then raise exception 'Message limit reached'; end if;
 insert into public.crosspath_messages(id,connection_id,sender,body) values(p_id,p_connection,auth.uid(),btrim(p_body)) on conflict(id) do nothing;
end $$;
revoke all on function public.crosspath_request(uuid),public.crosspath_respond(uuid,text),public.crosspath_send(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.crosspath_request(uuid),public.crosspath_respond(uuid,text),public.crosspath_send(uuid,uuid,text) to authenticated;

-- 202612030005_hardening.sql
-- Phase 10A: apply after migrations 001–004, in development first.

-- Serialize request creation per sender so concurrent requests cannot bypass the hourly cap.
create or replace function public.crosspath_request(p_recipient uuid) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r uuid;
begin
 if u is null or p_recipient is null or u=p_recipient or not public.crosspath_can_contact(u,p_recipient) then raise exception 'Request unavailable'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(u::text, 710));
 if not exists(select 1 from public.crosspath_profiles where user_id=u) or not exists(select 1 from public.crosspath_profiles where user_id=p_recipient) then raise exception 'Request unavailable'; end if;
 if (select count(*) from public.crosspath_connections where sender=u and created_at>now()-interval '1 hour')>=20 then raise exception 'Request limit reached'; end if;
 insert into public.crosspath_connections(sender,recipient) values(u,p_recipient) returning id into r; return r;
end $$;
-- Explicit participant and block checks, independent of implicit connection RLS.
drop policy message_read on public.crosspath_messages;
create policy message_read on public.crosspath_messages for select to authenticated using (exists(select 1 from public.crosspath_connections c where c.id=connection_id and c.status='accepted' and auth.uid() in (c.sender,c.recipient) and public.crosspath_can_contact(c.sender,c.recipient)));
-- Expired location rows remain inaccessible; maintenance is privileged only.
create function public.crosspath_purge_expired() returns void language sql security invoker set search_path='' as $$
 delete from public.crosspath_geo where expires_at <= now();
 delete from public.crosspath_presence where expires_at <= now();
$$;
revoke all on function public.crosspath_purge_expired() from public,anon,authenticated;
grant execute on function public.crosspath_purge_expired() to service_role;

-- 202612030006_geo_privacy.sql

create table public.crosspath_geo_rate (
 user_id uuid not null references auth.users(id) on delete cascade,
 action text not null check (action in ('publish','search')),
 window_start timestamptz not null,
 hits integer not null,
 primary key(user_id,action)
);
alter table public.crosspath_geo_rate enable row level security;
revoke all on public.crosspath_geo_rate from public,anon,authenticated;
create function public.crosspath_geo_rate_limit(p_action text,p_limit integer) returns void language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); n integer;
begin
 if u is null then raise exception 'Authentication required'; end if;
 insert into public.crosspath_geo_rate as r(user_id,action,window_start,hits)
 values(u,p_action,now(),1)
 on conflict(user_id,action) do update set
 hits=case when r.window_start <= now()-interval '1 minute' then 1 else r.hits+1 end,
 window_start=case when r.window_start <= now()-interval '1 minute' then now() else r.window_start end
 returning hits into n;
 if n > p_limit then raise exception 'Geographic discovery rate limit reached'; end if;
end $$;
revoke all on function public.crosspath_geo_rate_limit(text,integer) from public,anon,authenticated;
create index crosspath_geo_expiry_idx on public.crosspath_geo(expires_at);
create index crosspath_presence_expiry_idx on public.crosspath_presence(expires_at);
create or replace function public.crosspath_geo_publish(p_lat double precision,p_lon double precision) returns void language plpgsql security definer set search_path='' as $$
begin
 perform public.crosspath_geo_rate_limit('publish', 6);
 if auth.uid() is null or not exists(select 1 from public.crosspath_profiles where user_id=auth.uid()) then raise exception 'Profile required'; end if;
 if p_lat is null or p_lon is null or not (p_lat between -90 and 90 and p_lon between -180 and 180) then raise exception 'Invalid location'; end if;
 -- Round to roughly 1 km latitude resolution before storing.
 insert into public.crosspath_geo values(auth.uid(),extensions.st_setsrid(extensions.st_makepoint(round(p_lon::numeric,2)::double precision,round(p_lat::numeric,2)::double precision),4326)::extensions.geography,now()+interval '90 seconds') on conflict(user_id) do update set point=excluded.point,expires_at=excluded.expires_at;
end $$;
create or replace function public.crosspath_geo_search(p_radius integer) returns table(user_id uuid,display_name text,profession text,bio text,interests text[]) language plpgsql security definer set search_path='' as $$
begin
 perform public.crosspath_geo_rate_limit('search', 6);
 return query select p.user_id,p.display_name,p.profession,p.bio,p.interests from public.crosspath_geo me join public.crosspath_geo g on g.user_id<>me.user_id join public.crosspath_profiles p on p.user_id=g.user_id
 where me.user_id=auth.uid() and me.expires_at>now() and g.expires_at>now() and p_radius between 1 and 25 and extensions.st_dwithin(me.point,g.point,p_radius*1000.0) and not exists(select 1 from public.crosspath_blocks b where (b.user_id=me.user_id and b.blocked_id=g.user_id) or (b.user_id=g.user_id and b.blocked_id=me.user_id)) order by p.user_id limit 100;
end;
$$;
revoke all on function public.crosspath_geo_publish(double precision,double precision),public.crosspath_geo_search(integer) from public,anon,authenticated;
grant execute on function public.crosspath_geo_publish(double precision,double precision),public.crosspath_geo_search(integer) to authenticated;

-- 202612030007_reporting.sql

create table public.crosspath_message_reports (
 id uuid primary key default gen_random_uuid(),
 reporter uuid references auth.users on delete set null,
 message_id uuid not null,
 reported_sender uuid,
 evidence text not null,
 reason text not null check(reason in ('harassment','spam','unsafe','other')),
 created_at timestamptz not null default now(),
 unique(reporter,message_id)
);
alter table public.crosspath_message_reports enable row level security;
revoke all on public.crosspath_message_reports from public,anon,authenticated;
grant select,delete on public.crosspath_message_reports to service_role;
create function public.crosspath_report_message(p_message uuid,p_reason text) returns void
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); m public.crosspath_messages;
begin
 if u is null or p_reason is null or p_reason not in ('harassment','spam','unsafe','other') then raise exception 'Report unavailable'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(u::text, 107));
 select msg.* into m from public.crosspath_messages msg join public.crosspath_connections c on c.id=msg.connection_id
 where msg.id=p_message and msg.sender<>u and u in (c.sender,c.recipient) and c.status='accepted';
 if not found then raise exception 'Report unavailable'; end if;
 if (select count(*) from public.crosspath_message_reports where reporter=u and created_at>now()-interval '1 hour')>=20 then raise exception 'Report limit reached'; end if;
 insert into public.crosspath_message_reports(reporter,message_id,reported_sender,evidence,reason) values(u,m.id,m.sender,m.body,p_reason) on conflict(reporter,message_id) do nothing;
end $$;
revoke all on function public.crosspath_report_message(uuid,text) from public,anon,authenticated;
grant execute on function public.crosspath_report_message(uuid,text) to authenticated;

-- 202612030008_realtime.sql

do $$ begin
 if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='crosspath_messages') then
  alter publication supabase_realtime add table public.crosspath_messages;
 end if;
end $$;

-- 202612030009_registered_only.sql

create function public.crosspath_require_registered() returns void
language plpgsql stable security invoker set search_path='' as $$
begin
 if auth.uid() is null or (auth.jwt()->>'is_anonymous') is distinct from 'false' then
  raise exception 'Registered account required' using errcode='42501';
 end if;
end $$;
revoke all on function public.crosspath_require_registered() from public, anon, authenticated;
grant execute on function public.crosspath_require_registered() to authenticated;
do $$ declare t text; begin
 foreach t in array array['crosspath_profiles','crosspath_devices','crosspath_presence','crosspath_blocks','crosspath_privacy','crosspath_geo','crosspath_geo_rate','crosspath_connections','crosspath_messages','crosspath_message_reports'] loop
 execute format('create policy registered_only on public.%I as restrictive for all to authenticated using ((select auth.jwt()->>''is_anonymous'') = ''false'') with check ((select auth.jwt()->>''is_anonymous'') = ''false'')',t);
 end loop;
end $$;
create or replace function public.crosspath_heartbeat(p_device uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
 perform public.crosspath_require_registered();
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if not exists(select 1 from public.crosspath_privacy where user_id=auth.uid() and presence_enabled) then raise exception 'Presence disabled'; end if;
 insert into public.crosspath_presence(user_id,device_id,expires_at) values(auth.uid(),p_device,now()+interval '90 seconds') on conflict(user_id,device_id) do update set expires_at=excluded.expires_at;
end $$;
create or replace function public.crosspath_geo_publish(p_lat double precision,p_lon double precision) returns void language plpgsql security definer set search_path='' as $$
begin
 perform public.crosspath_require_registered();
 perform public.crosspath_geo_rate_limit('publish', 6);
 if auth.uid() is null or not exists(select 1 from public.crosspath_profiles where user_id=auth.uid()) then raise exception 'Profile required'; end if;
 if p_lat is null or p_lon is null or not (p_lat between -90 and 90 and p_lon between -180 and 180) then raise exception 'Invalid location'; end if;
 -- Round to roughly 1 km latitude resolution before storing.
 insert into public.crosspath_geo values(auth.uid(),extensions.st_setsrid(extensions.st_makepoint(round(p_lon::numeric,2)::double precision,round(p_lat::numeric,2)::double precision),4326)::extensions.geography,now()+interval '90 seconds') on conflict(user_id) do update set point=excluded.point,expires_at=excluded.expires_at;
end $$;
create or replace function public.crosspath_geo_search(p_radius integer) returns table(user_id uuid,display_name text,profession text,bio text,interests text[]) language plpgsql security definer set search_path='' as $$
begin
 perform public.crosspath_require_registered();
 perform public.crosspath_geo_rate_limit('search', 6);
 return query select p.user_id,p.display_name,p.profession,p.bio,p.interests from public.crosspath_geo me join public.crosspath_geo g on g.user_id<>me.user_id join public.crosspath_profiles p on p.user_id=g.user_id
 where me.user_id=auth.uid() and me.expires_at>now() and g.expires_at>now() and p_radius between 1 and 25 and extensions.st_dwithin(me.point,g.point,p_radius*1000.0) and not exists(select 1 from public.crosspath_blocks b where (b.user_id=me.user_id and b.blocked_id=g.user_id) or (b.user_id=g.user_id and b.blocked_id=me.user_id)) order by p.user_id limit 100;
end;
$$;
create or replace function public.crosspath_request(p_recipient uuid) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r uuid;
begin
 perform public.crosspath_require_registered();
 if u is null or p_recipient is null or u=p_recipient or not public.crosspath_can_contact(u,p_recipient) then raise exception 'Request unavailable'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(u::text, 710));
 if not exists(select 1 from public.crosspath_profiles where user_id=u) or not exists(select 1 from public.crosspath_profiles where user_id=p_recipient) then raise exception 'Request unavailable'; end if;
 if (select count(*) from public.crosspath_connections where sender=u and created_at>now()-interval '1 hour')>=20 then raise exception 'Request limit reached'; end if;
 insert into public.crosspath_connections(sender,recipient) values(u,p_recipient) returning id into r; return r;
end $$;
create or replace function public.crosspath_respond(p_id uuid,p_status text) returns void language plpgsql security definer set search_path='' as $$ begin
 perform public.crosspath_require_registered();
 update public.crosspath_connections set status=p_status where id=p_id and status='pending' and public.crosspath_can_contact(sender,recipient) and ((recipient=auth.uid() and p_status in ('accepted','declined')) or (sender=auth.uid() and p_status='cancelled'));
 if not found then raise exception 'Request unavailable'; end if;
end $$;
create or replace function public.crosspath_send(p_connection uuid,p_id uuid,p_body text) returns void language plpgsql security definer set search_path='' as $$ declare c public.crosspath_connections; begin
 perform public.crosspath_require_registered();
 select * into c from public.crosspath_connections where id=p_connection and status='accepted' for update;
 if not found or auth.uid() is null or not public.crosspath_can_contact(c.sender,c.recipient) then raise exception 'Conversation unavailable'; end if;
 if (select count(*) from public.crosspath_messages where sender=auth.uid() and created_at>now()-interval '1 minute')>=60 then raise exception 'Message limit reached'; end if;
 insert into public.crosspath_messages(id,connection_id,sender,body) values(p_id,p_connection,auth.uid(),btrim(p_body)) on conflict(id) do nothing;
end $$;
create or replace function public.crosspath_report_message(p_message uuid,p_reason text) returns void
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); m public.crosspath_messages;
begin
 perform public.crosspath_require_registered();
 if u is null or p_reason is null or p_reason not in ('harassment','spam','unsafe','other') then raise exception 'Report unavailable'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(u::text, 107));
 select msg.* into m from public.crosspath_messages msg join public.crosspath_connections c on c.id=msg.connection_id
 where msg.id=p_message and msg.sender<>u and u in (c.sender,c.recipient) and c.status='accepted';
 if not found then raise exception 'Report unavailable'; end if;
 if (select count(*) from public.crosspath_message_reports where reporter=u and created_at>now()-interval '1 hour')>=20 then raise exception 'Report limit reached'; end if;
 insert into public.crosspath_message_reports(reporter,message_id,reported_sender,evidence,reason) values(u,m.id,m.sender,m.body,p_reason) on conflict(reporter,message_id) do nothing;
end $$;
create or replace function public.crosspath_geo_stop() returns void language plpgsql security definer set search_path='' as $$ begin
 perform public.crosspath_require_registered();
 delete from public.crosspath_geo where user_id=auth.uid();
end $$;
create or replace function public.crosspath_can_contact(a uuid,b uuid) returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(auth.jwt()->>'is_anonymous' = 'false',false) and auth.uid() in (a,b) and not exists(select 1 from public.crosspath_blocks where (user_id=a and blocked_id=b) or (user_id=b and blocked_id=a));
$$;
revoke all on function public.crosspath_touch_profile(),public.crosspath_clear_presence() from public,anon,authenticated;

-- 202612030010_cleanup.sql

select cron.schedule('crosspath-purge-expired','* * * * *', 'select public.crosspath_purge_expired();');

commit;
