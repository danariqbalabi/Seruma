create function public.seruma_task_series(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  request uuid := (payload->>'request')::uuid;
  first_day date := (payload->>'date')::date;
  period text := payload->>'repeat';
  count_days int;
  stride int;
  h private.households;
begin
  select * into h from private.households where family_id=auth.uid() and ended_at is null for update;
  if not found then raise exception 'Hanya keluarga yang bisa menjadwalkan tugas.'; end if;
  if request is null or first_day is null or coalesce(length(trim(payload->>'title')),0) not between 1 and 100
    or coalesce(payload->>'slot','') not in ('Pagi','Siang','Sore')
    or coalesce(period,'') not in ('Harian selama 7 hari','Mingguan selama 4 minggu') then
    raise exception 'Lengkapi jadwal pengulangan tugas.';
  end if;
  if exists(select 1 from private.entries where author=auth.uid() and request_id=request) then return public.seruma_snapshot(); end if;
  count_days := case when period='Harian selama 7 hari' then 7 else 4 end;
  stride := case when period='Harian selama 7 hari' then 1 else 7 end;
  insert into private.entries(household_id,kind,status,author,request_id,data)
    select h.id,'task','todo',auth.uid(),case when i=0 then request end,
    jsonb_build_object('title',trim(payload->>'title'),'date',first_day+i*stride,'slot',payload->>'slot','series',request,'repeat',period)
    from generate_series(0,count_days-1) i;
  return public.seruma_snapshot();
end;
$$;
revoke all on function public.seruma_task_series(jsonb) from public,anon;
grant execute on function public.seruma_task_series(jsonb) to authenticated;
