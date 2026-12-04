begin;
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
commit;
