begin;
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
commit;
