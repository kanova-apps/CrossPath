select tablename, rowsecurity from pg_tables where schemaname='public' and tablename like 'crosspath_%' order by tablename;
select tablename, policyname, permissive, roles from pg_policies where schemaname='public' and tablename like 'crosspath_%' order by tablename,policyname;
select jobid,jobname,schedule,active,username from cron.job where jobname='crosspath-purge-expired';
select has_function_privilege('authenticated','public.submit_safety_report(uuid,uuid,text,text,text,text)','EXECUTE') as authenticated_safety_rpc, has_function_privilege('service_role','public.submit_safety_report(uuid,uuid,text,text,text,text)','EXECUTE') as service_safety_rpc;
