begin;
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
commit;
