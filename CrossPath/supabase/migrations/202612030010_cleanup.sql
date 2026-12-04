begin;
select cron.schedule('crosspath-purge-expired','* * * * *', 'select public.crosspath_purge_expired();');
commit;
