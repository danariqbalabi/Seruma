create table private.proofs(
 entry_id uuid primary key references private.entries(id) on delete cascade,
 jpeg bytea not null check(octet_length(jpeg) between 4 and 299999),
 created_at timestamptz not null default now(),
 expires_at timestamptz
);
alter table private.proofs enable row level security;
create index proof_expiry on private.proofs(expires_at) where expires_at is not null;

create function public.seruma_proof(entry uuid, image_base64 text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  e private.entries;
  h private.households;
  f private.proofs;
  bytes bytea;
begin
  select * into e from private.entries where id=entry and kind in ('payment','task');
  select * into h from private.households where id=e.household_id and auth.uid() in(family_id,worker_id) for share;
  if h.id is null then raise exception 'Bukti tidak tersedia.'; end if;
  if image_base64 is not null then
    if h.ended_at is not null or (e.kind='task' and (auth.uid() is distinct from h.worker_id or e.status<>'done'))
      or (e.kind='payment' and (auth.uid() is distinct from h.family_id or e.status<>'recorded')) then
      raise exception 'Unggah bukti tidak tersedia untuk peran atau status ini.'; end if;
    if length(image_base64)>400000 then raise exception 'Foto melebihi 300 KB.'; end if;
    bytes:=decode(image_base64,'base64');
    if octet_length(bytes) not between 4 and 299999 or substring(bytes from 1 for 2)<>decode('ffd8','hex')
      or substring(bytes from octet_length(bytes)-1 for 2)<>decode('ffd9','hex') then raise exception 'Foto JPEG tidak valid.'; end if;
    insert into private.proofs(entry_id,jpeg,expires_at) values(entry,bytes,case when e.kind='task' then now()+interval '7 days' end)
      on conflict(entry_id) do nothing;
    if not found then raise exception 'Bukti sudah tercatat.'; end if;
  end if;
  select * into f from private.proofs where entry_id=entry and (expires_at is null or expires_at>now());
  if not found then return '{}'::jsonb; end if;
  return jsonb_build_object('image',replace(encode(f.jpeg,'base64'),chr(10),''),'expires_at',f.expires_at);
end;
$$;
revoke all on function public.seruma_proof(uuid,text) from public,anon;
grant execute on function public.seruma_proof(uuid,text) to authenticated;

create function private.purge_expired_proofs() returns void language sql set search_path='' as $$
 delete from private.proofs where expires_at <= now();
$$;
revoke all on function private.purge_expired_proofs() from public,anon,authenticated;

do $$
begin
 if exists(select 1 from pg_available_extensions where name='pg_cron') then
   create extension if not exists pg_cron;
   perform cron.schedule('seruma-purge-task-proofs','*/5 * * * *','select private.purge_expired_proofs()');
 end if;
end;
$$;
