begin;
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
commit;
