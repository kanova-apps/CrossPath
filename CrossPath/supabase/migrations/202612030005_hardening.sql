-- Phase 10A: apply after migrations 001–004, in development first.
begin;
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
commit;
