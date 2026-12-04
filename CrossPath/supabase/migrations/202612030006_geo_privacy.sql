begin;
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
commit;
