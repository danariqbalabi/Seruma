create schema if not exists private;
revoke all on schema private from public;

create table private.households (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references auth.users(id) unique,
  worker_id uuid references auth.users(id) unique,
  name text not null check (char_length(name) between 1 and 100),
  invite text unique,
  invite_until timestamptz,
  ended_at timestamptz,
  check (worker_id is distinct from family_id)
);

create table private.invite_attempts (
  user_id uuid not null references auth.users(id) on delete cascade,
  bucket bigint not null,
  attempts int not null,
  primary key (user_id, bucket)
);

create table private.entries (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references private.households(id),
  kind text not null check (kind in ('task','leave','agreement','payment','message')),
  status text not null,
  data jsonb not null default '{}',
  author uuid not null references auth.users(id),
  request_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (author, request_id)
);
create index entries_household on private.entries(household_id, kind, created_at);

alter table private.households enable row level security;
alter table private.invite_attempts enable row level security;
alter table private.entries enable row level security;

create function public.seruma_snapshot() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  h private.households;
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  select * into h from private.households where family_id = actor or worker_id = actor;
  if not found then return '{}'::jsonb; end if;
  return jsonb_build_object(
    'id', h.id, 'name', h.name, 'family', h.family_id = actor,
    'paired', h.worker_id is not null, 'ended', h.ended_at is not null,
    'invite', case when h.family_id = actor and h.invite_until > now() then h.invite end,
    'entries', coalesce((select jsonb_agg(to_jsonb(e) - 'author' - 'request_id' - 'household_id'
      order by e.created_at desc, e.id) from private.entries e
      where e.household_id = h.id and (h.family_id = actor or e.status <> 'draft')), '[]'::jsonb)
  );
end;
$$;

create function public.seruma_action(action text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  h private.households;
  e private.entries;
  is_family boolean;
  request uuid := (payload->>'request')::uuid;
  title text := trim(coalesce(payload->>'title',''));
  note text := trim(coalesce(payload->>'note',''));
  request_count int;
  selected_date date;
  timeslot text;
  payment_amount bigint;
  start_date date;
  birth_date date;
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  if char_length(title) > 100 or char_length(note) > 2000 then raise exception 'Isian terlalu panjang.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text, 0));
  select * into h from private.households where family_id = actor or worker_id = actor for update;

  if action = 'create' then
    if h.id is not null or title = '' then raise exception 'Nama rumah tangga diperlukan untuk membuka hubungan kerja baru.'; end if;
    insert into private.households (family_id, name) values (actor, title);
    return public.seruma_snapshot();
  elsif action = 'join' then
    if h.id is not null then raise exception 'Akun sudah terhubung dengan rumah tangga.'; end if;
    insert into private.invite_attempts values (actor, floor(extract(epoch from now()) / 900), 1)
      on conflict (user_id,bucket) do update set attempts = invite_attempts.attempts + 1
      returning attempts into request_count;
    if request_count > 10 then
      return jsonb_build_object('error','Terlalu banyak percobaan. Coba lagi nanti.');
    end if;
    update private.households set worker_id = actor, invite = null, invite_until = null
      where invite = upper(title) and invite_until > now() and worker_id is null and ended_at is null;
    if not found then return jsonb_build_object('error','Kode salah atau sudah kedaluwarsa.'); end if;
    return public.seruma_snapshot();
  end if;

  if h.id is null or h.ended_at is not null then raise exception 'Hubungan kerja tidak aktif.'; end if;
  is_family := h.family_id = actor;
  if request is not null and exists (select 1 from private.entries where author = actor and request_id = request) then
    return public.seruma_snapshot();
  end if;

  if action = 'invite' and is_family and h.worker_id is null then
    update private.households set invite = upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)),
      invite_until = now() + interval '24 hours' where id = h.id;
  elsif action = 'end' then
    update private.households set ended_at = now(), invite = null, invite_until = null where id = h.id;
  elsif action = 'task' and is_family then
    selected_date := (payload->>'date')::date;
    timeslot := payload->>'slot';
    if title = '' or selected_date is null or timeslot is null or timeslot not in ('Pagi','Siang','Sore') then
      raise exception 'Isi nama, tanggal, dan waktu tugas.';
    end if;
    insert into private.entries (household_id,kind,status,author,request_id,data)
      values (h.id,'task','todo',actor,request,jsonb_build_object('title',title,'date',selected_date,'slot',timeslot));
  elsif action = 'leave' and not is_family then
    selected_date := (payload->>'date')::date;
    if selected_date is null or note = '' then raise exception 'Isi tanggal dan alasan izin.'; end if;
    insert into private.entries (household_id,kind,status,author,request_id,data)
      values (h.id,'leave','pending',actor,request,jsonb_build_object('note',note,'date',selected_date));
  elsif action = 'agreement' and is_family then
    payment_amount := (payload->>'amount')::bigint;
    start_date := (payload->>'date')::date;
    birth_date := (payload->>'birth')::date;
    if title = '' or note = '' or coalesce(payment_amount,0) <= 0 or payment_amount > 1000000000
        or start_date is null or birth_date is null then
      raise exception 'Lengkapi lingkup, jadwal, upah, tanggal lahir dan mulai kerja.';
    end if;
    if birth_date > (start_date - interval '18 years')::date then
      raise exception 'Untuk perekrutan baru, usia pada tanggal mulai kerja harus minimal 18 tahun.';
    end if;
    insert into private.entries (household_id,kind,status,author,request_id,data)
      values (h.id,'agreement','draft',actor,request,jsonb_build_object('title',title,'note',note,
        'amount',payment_amount,'date',start_date,'birth',birth_date));
  elsif action = 'payment' and is_family and h.worker_id is not null then
    payment_amount := (payload->>'amount')::bigint;
    selected_date := (payload->>'date')::date;
    if title not in ('Gaji','THR','Penyesuaian') or coalesce(payment_amount,0) <= 0
        or payment_amount > 1000000000 or selected_date is null or note = '' then
      raise exception 'Lengkapi jenis, tanggal, nominal, dan rincian pembayaran.';
    end if;
    insert into private.entries (household_id,kind,status,author,request_id,data)
      values (h.id,'payment','recorded',actor,request,jsonb_build_object('title',title,'note',note,
        'amount',payment_amount,'date',selected_date));
  else
    select * into e from private.entries where id = (payload->>'id')::uuid and household_id = h.id for update;
    if not found then raise exception 'Data tidak ditemukan atau akses ditolak.'; end if;
    if action = 'done' and not is_family and e.kind = 'task' and e.status in ('todo','done') then
      update private.entries set status = 'done', updated_at = now() where id = e.id and status = 'todo';
    elsif action in ('approve_leave','decline_leave') and is_family and e.kind='leave' and e.status='pending' then
      update private.entries set status = case when action='approve_leave' then 'approved' else 'declined' end,
        updated_at=now() where id=e.id;
    elsif action = 'submit_agreement' and is_family and e.kind='agreement' and e.status='draft' and h.worker_id is not null then
      update private.entries set status='revised', updated_at=now()
        where household_id=h.id and kind='agreement' and status='pending';
      update private.entries set status='pending', updated_at=now() where id=e.id;
    elsif action = 'accept_agreement' and not is_family and e.kind='agreement' and e.status='pending' then
      update private.entries set status='superseded', updated_at=now()
        where household_id=h.id and kind='agreement' and status='active';
      update private.entries set status='active', updated_at=now() where id=e.id;
    elsif action = 'revise_agreement' and not is_family and e.kind='agreement' and e.status='pending' then
      update private.entries set status='revised', updated_at=now() where id=e.id;
    elsif action = 'confirm_payment' and not is_family and e.kind='payment' and e.status='recorded' then
      update private.entries set status='confirmed', updated_at=now() where id=e.id;
    elsif action = 'dispute_payment' and not is_family and e.kind='payment' and e.status='recorded' and note <> '' then
      update private.entries set status='discussion', data=data || jsonb_build_object('reason',note,'discussion_at',now()),
        updated_at=now() where id=e.id;
    elsif action = 'message' and e.kind='payment' and e.status='discussion' and note <> '' then
      insert into private.entries (household_id,kind,status,author,request_id,data)
        values(h.id,'message','sent',actor,request,jsonb_build_object('payment',e.id,'note',note,'family',is_family));
      update private.entries set data=data - 'family_agreed' - 'worker_agreed', updated_at=now() where id=e.id;
    elsif action = 'resolve' and e.kind='payment' and e.status='discussion' then
      if not exists (select 1 from private.entries where household_id=h.id and kind='message' and data->>'payment'=e.id::text) then
        raise exception 'Catat hasil pembahasan terlebih dahulu.';
      end if;
      update private.entries set status=case
          when is_family and coalesce((data->>'worker_agreed')::boolean,false) then 'resolved'
          when not is_family and coalesce((data->>'family_agreed')::boolean,false) then 'resolved'
          else 'discussion' end,
        data=data || jsonb_build_object(case when is_family then 'family_agreed' else 'worker_agreed' end,true),
        updated_at=now() where id=e.id;
    else
      raise exception 'Aksi tidak tersedia untuk peran atau status ini.';
    end if;
  end if;
  return public.seruma_snapshot();
end;
$$;

revoke all on function public.seruma_snapshot() from public, anon;
revoke all on function public.seruma_action(text,jsonb) from public, anon;
grant execute on function public.seruma_snapshot() to authenticated;
grant execute on function public.seruma_action(text,jsonb) to authenticated;
