begin;
do $$ begin
 if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='crosspath_messages') then
  alter publication supabase_realtime add table public.crosspath_messages;
 end if;
end $$;
commit;
