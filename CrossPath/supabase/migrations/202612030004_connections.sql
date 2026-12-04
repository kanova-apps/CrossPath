begin;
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
commit;
