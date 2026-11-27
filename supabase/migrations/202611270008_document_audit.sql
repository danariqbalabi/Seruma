create table private.audit_hashes (
  hash_hex text primary key,
  household_id uuid not null references private.households(id),
  snapshot jsonb not null,
  generated_at timestamptz not null
);
alter table private.audit_hashes enable row level security;

create function public.seruma_document(entry uuid) returns jsonb
language plpgsql security definer set search_path='' set timezone='UTC' as $$
declare
  document jsonb;
  household uuid;
  stamp timestamptz := clock_timestamp();
  code text;
begin
  select h.id, jsonb_build_object(
    'household_id',h.id,'name',h.name,'generated_at',stamp,
    'entry',to_jsonb(e)-'author'-'request_id'-'household_id',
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

create function public.seruma_verify(code text) returns jsonb language sql stable security definer set search_path='' as $$
 select a.snapshot from private.audit_hashes a join private.households h on h.id=a.household_id
 where a.hash_hex=lower(trim(code)) and auth.uid() in(h.family_id,h.worker_id);
$$;
revoke all on function public.seruma_document(uuid),public.seruma_verify(text) from public,anon;
grant execute on function public.seruma_document(uuid),public.seruma_verify(text) to authenticated;
