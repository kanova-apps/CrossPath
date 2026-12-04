-- Run as postgres in development. Requires two existing test auth users.
begin;
do $$ begin if (select count(*) from auth.users)<2 then raise exception 'Create two test accounts first'; end if; end $$;
select set_config('request.jwt.claim.sub',(select id::text from auth.users order by id limit 1),true);
set local role authenticated;
insert into public.crosspath_privacy(presence_enabled) values(false) on conflict(user_id) do update set presence_enabled=false;
do $$ begin
 if exists(select 1 from public.crosspath_privacy where user_id<>auth.uid()) then raise exception 'RLS leak'; end if;
 if has_table_privilege('authenticated','public.crosspath_presence','INSERT') then raise exception 'Direct presence write allowed'; end if;
 begin perform public.crosspath_heartbeat(gen_random_uuid()); raise exception 'Unexpected heartbeat success'; exception when raise_exception then if sqlerrm <> 'Presence disabled' then raise; end if; end;
end $$;
rollback;
