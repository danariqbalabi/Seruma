create table private.uma_usage (
  actor uuid primary key references auth.users(id) on delete cascade,
  window_start timestamptz not null,
  calls int not null
);
alter table private.uma_usage enable row level security;

create table private.task_batches (
  actor uuid not null references auth.users(id) on delete cascade,
  request uuid not null,
  household_id uuid not null references private.households(id) on delete cascade,
  digest bytea not null,
  primary key (actor, request)
);
alter table private.task_batches enable row level security;

create function public.seruma_uma_context(operation text, agreement uuid default null) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  h private.households;
  target private.entries;
  baseline private.entries;
  used int;
  stamp timestamptz := statement_timestamp();
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  select * into h from private.households where ended_at is null and actor in (family_id,worker_id);
  if h.id is null or operation is null or operation not in ('leave','receipt','agreement','tasks')
    or (operation in ('receipt','tasks') and actor<>h.family_id)
    or (operation='receipt' and h.worker_id is null)
    or (operation='leave' and actor=h.family_id) then raise exception 'Uma belum tersedia untuk akun ini.'; end if;

  if operation='agreement' then
    select * into target from private.entries where id=agreement and household_id=h.id
      and kind='agreement' and status in ('pending','active');
    if target.id is null then raise exception 'Perjanjian tidak tersedia.'; end if;
    select * into baseline from private.entries where household_id=h.id and kind='agreement'
      and status=case when target.status='pending' then 'active' else 'superseded' end
      order by updated_at desc,id limit 1;
  end if;

  insert into private.uma_usage as quota values(actor,stamp,1)
  on conflict on constraint uma_usage_pkey do update set
    calls=case when quota.window_start<=stamp-interval '1 hour' then 1 else quota.calls+1 end,
    window_start=case when quota.window_start<=stamp-interval '1 hour' then stamp else quota.window_start end
  where quota.calls<20 or quota.window_start<=stamp-interval '1 hour'
  returning calls into used;
  if used is null then return jsonb_build_object('limited',true); end if;

  if operation='agreement' then
    return jsonb_build_object('before',case when baseline.id is not null then
      (baseline.data-'birth'-'note') end,'after',target.data-'birth'-'note');
  end if;
  return '{}'::jsonb;
end;
$$;

create function public.seruma_task_batch(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  batch_request uuid := (payload->>'request')::uuid;
  tasks jsonb := payload->'tasks';
  fingerprint bytea;
  previous private.task_batches;
  h private.households;
  item jsonb;
  task_number int := 0;
  title text;
  day date;
  slot text;
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,0));
  select * into h from private.households where family_id=actor and ended_at is null for update;
  if h.id is null then raise exception 'Hanya keluarga yang bisa menyimpan jadwal.'; end if;
  if batch_request is null or jsonb_typeof(tasks) is distinct from 'array' then raise exception 'Pilih tugas yang akan disimpan.'; end if;
  if jsonb_array_length(tasks) not between 1 and 10 then raise exception 'Simpan 1 sampai 10 tugas.'; end if;
  fingerprint := sha256(convert_to(tasks::text,'UTF8'));
  select * into previous from private.task_batches b where b.actor=auth.uid() and b.request=batch_request;
  if found then
    if previous.household_id<>h.id or previous.digest<>fingerprint then raise exception 'Referensi jadwal sudah dipakai.'; end if;
    return public.seruma_snapshot();
  end if;

  for item in select value from jsonb_array_elements(tasks) loop
    task_number := task_number+1;
    title := trim(coalesce(item->>'title',''));
    slot := item->>'slot';
    begin
      day := (item->>'date')::date;
    exception when invalid_datetime_format or datetime_field_overflow then
      raise exception 'Periksa tanggal tugas nomor %.',task_number;
    end;
    if char_length(title) not between 1 and 100 or day is null or slot is null or slot not in ('Pagi','Siang','Sore') then
      raise exception 'Lengkapi nama, tanggal, dan waktu tugas nomor %.',task_number;
    end if;
    insert into private.entries(household_id,kind,status,author,data)
      values(h.id,'task','todo',actor,jsonb_build_object('title',title,'date',day,'slot',slot));
  end loop;
  insert into private.task_batches values(actor,batch_request,h.id,fingerprint);
  return public.seruma_snapshot();
end;
$$;

create function public.seruma_leave_proposal(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  request uuid := (payload->>'request')::uuid;
  day date := (payload->>'date')::date;
  proposed date := (payload->>'proposed_date')::date;
  h private.households;
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  if request is null or day is null or proposed is null or proposed=day then raise exception 'Pilih tanggal pengganti yang berbeda.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,0));
  select * into h from private.households where worker_id=actor and ended_at is null for update;
  if h.id is null then raise exception 'Hanya pekerja yang bisa mengajukan izin.'; end if;
  if exists(select 1 from private.entries e where e.author=actor and e.request_id=request) then
    return public.seruma_snapshot();
  end if;
  perform public.seruma_action('leave',payload-'proposed_date');
  update private.entries e set data=e.data || jsonb_build_object('proposed_date',proposed)
    where e.author=actor and e.request_id=request and e.household_id=h.id and e.kind='leave';
  return public.seruma_snapshot();
end;
$$;

revoke all on function public.seruma_uma_context(text,uuid), public.seruma_task_batch(jsonb), public.seruma_leave_proposal(jsonb) from public,anon;
grant execute on function public.seruma_uma_context(text,uuid), public.seruma_task_batch(jsonb), public.seruma_leave_proposal(jsonb) to authenticated;
