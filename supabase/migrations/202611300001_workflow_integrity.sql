alter table private.households add column task_preset text;

create or replace function public.seruma_snapshot() returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  h private.households;
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  select * into h from private.households
    where family_id=actor or worker_id=actor
    order by ended_at desc nulls first limit 1;
  if not found then return '{}'::jsonb; end if;
  return jsonb_build_object(
    'id',h.id,'name',h.name,'family',h.family_id=actor,
    'paired',h.worker_id is not null,'ended',h.ended_at is not null,
    'ended_at',h.ended_at,'task_preset',h.task_preset,
    'invite',case when h.family_id=actor and h.invite_until>now() then h.invite end,
    'entries',coalesce((select jsonb_agg(
      (to_jsonb(e)-'author'-'request_id'-'household_id') ||
      jsonb_build_object('data', e.data-'birth')
      order by e.created_at desc,e.id)
      from private.entries e
      where e.household_id=h.id and (h.family_id=actor or e.status<>'draft')), '[]'::jsonb)
  );
end;
$$;

alter function public.seruma_preset(jsonb) set schema private;
revoke all on function private.seruma_preset(jsonb) from public,anon,authenticated;
create function public.seruma_preset(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
  perform private.seruma_preset(payload);
  update private.households set task_preset=payload->>'preset'
    where family_id=auth.uid() and ended_at is null;
  return public.seruma_snapshot();
end;
$$;
revoke all on function public.seruma_preset(jsonb) from public,anon;
grant execute on function public.seruma_preset(jsonb) to authenticated;

create function private.require_agreement_terms() returns trigger
language plpgsql set search_path='' as $$
begin
  if jsonb_typeof(new.data->'terms') is distinct from 'object' then
    raise exception 'Lengkapi jadwal, identitas, dan hak di versi perjanjian baru.';
  end if;
  return new;
end;
$$;
create trigger require_agreement_terms before update of status on private.entries
for each row when (new.kind='agreement' and old.status is distinct from new.status
  and new.status in ('pending','active'))
execute function private.require_agreement_terms();

create or replace function public.seruma_action(action text,payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  actor uuid := auth.uid();
  request uuid := (payload->>'request')::uuid;
  h private.households;
  task private.entries;
  original private.entries;
  title text := trim(coalesce(payload->>'title',''));
  slot text := payload->>'slot';
  day date;
  payment uuid;
  attachment text := payload->>'proof_base64';
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  -- Keep the lock order consistent across payment, advance and agreement paths.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,0));
  if action='agreement' then return public.seruma_agreement(payload); end if;

  if action in ('edit_task','cancel_task') then
    select * into h from private.households where family_id=actor and ended_at is null for update;
    select * into task from private.entries
      where id=(payload->>'id')::uuid and household_id=h.id and kind='task' for update;
    if task.id is null then raise exception 'Tugas tidak tersedia.'; end if;
    if action='cancel_task' and task.status='cancelled' then return public.seruma_snapshot(); end if;
    if task.status<>'todo' then raise exception 'Hanya tugas yang belum selesai yang bisa diubah.'; end if;
    if action='cancel_task' then
      update private.entries set status='cancelled',updated_at=now() where id=task.id;
    else
      day := (payload->>'date')::date;
      if char_length(title) not between 1 and 100 or day is null
        or slot is null or slot not in ('Pagi','Siang','Sore') then raise exception 'Lengkapi nama, tanggal, dan waktu tugas.'; end if;
      update private.entries set data=data || jsonb_build_object('title',title,'date',day,'slot',slot),
        updated_at=now() where id=task.id;
    end if;
    return public.seruma_snapshot();
  end if;

  if action='payment' and (attachment is not null or payload ? 'corrects_id') then
    if request is null then raise exception 'Referensi pembayaran diperlukan.'; end if;
    if length(attachment)>400000 then raise exception 'Foto melebihi 300 KB.'; end if;
    if exists(select 1 from private.entries where author=actor and request_id=request) then
      return public.seruma_snapshot();
    end if;
    if payload ? 'corrects_id' then
      select * into h from private.households where family_id=actor and ended_at is null for update;
      select * into original from private.entries where id=(payload->>'corrects_id')::uuid
        and household_id=h.id and kind='payment' and not (data ? 'corrects_id');
      if original.id is null or payload->>'title' is distinct from 'Penyesuaian' or payload ? 'advance_id' then
        raise exception 'Pilih pembayaran asal yang valid.';
      end if;
    end if;
    perform private.seruma_action_v2(action,payload - 'proof_base64');
    select id into payment from private.entries where author=actor and request_id=request and kind='payment';
    if original.id is not null then
      update private.entries set data=data || jsonb_build_object('corrects_id',original.id) where id=payment;
    end if;
    if attachment is not null then perform public.seruma_proof(payment,attachment); end if;
    return public.seruma_snapshot();
  end if;
  return private.seruma_action_v2(action,payload);
end;
$$;

create or replace function public.seruma_archives() returns jsonb
language sql stable security definer set search_path='' as $$
select coalesce(jsonb_agg(jsonb_build_object(
  'id',h.id,'name',h.name,'ended_at',h.ended_at,
  'entries',coalesce((select jsonb_agg(
    jsonb_build_object('id',e.id,'kind',e.kind,'status',e.status,
      'data',e.data-'birth','created_at',e.created_at,'updated_at',e.updated_at)
    order by e.created_at desc,e.id)
    from private.entries e where e.household_id=h.id and (h.family_id=auth.uid() or e.status<>'draft')
  ),'[]'::jsonb)
) order by h.ended_at desc),'[]'::jsonb)
from private.households h where h.ended_at is not null and auth.uid() in (h.family_id,h.worker_id);
$$;

create or replace function public.seruma_document(entry uuid) returns jsonb
language plpgsql security definer set search_path='' set timezone='UTC' as $$
declare
  document jsonb;
  household uuid;
  stamp timestamptz := clock_timestamp();
  code text;
begin
  select h.id, jsonb_build_object(
    'household_id',h.id,'name',h.name,'generated_at',stamp,
    'entry',(to_jsonb(e)-'author'-'request_id'-'household_id') || jsonb_build_object('data',e.data-'birth'),
    'messages',coalesce((select jsonb_agg(to_jsonb(m)-'author'-'request_id'-'household_id' order by m.created_at,m.id)
      from private.entries m where m.household_id=h.id and m.kind='message' and m.data->>'payment'=e.id::text),'[]'::jsonb))
  into household, document from private.entries e join private.households h on h.id=e.household_id
  where e.id=entry and e.kind in ('agreement','payment') and auth.uid() in(h.family_id,h.worker_id)
    and (e.status<>'draft' or auth.uid()=h.family_id);
  if document is null then raise exception 'Dokumen tidak tersedia.'; end if;
  code := encode(sha256(convert_to(document::text,'UTF8')),'hex');
  insert into private.audit_hashes values(code,household,document,stamp);
  return jsonb_build_object('code',code,'snapshot',document);
end;
$$;
