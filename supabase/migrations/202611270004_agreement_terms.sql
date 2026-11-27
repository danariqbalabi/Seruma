create function public.seruma_agreement(payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
  terms jsonb := payload->'terms';
  request uuid := (payload->>'request')::uuid;

begin
  if request is null or jsonb_typeof(terms) is distinct from 'object'
    or not (terms ?& array['hours','rest_days','break_minutes','identity','health','thr','insurance'])
    or jsonb_typeof(terms->'hours') is distinct from 'number'
    or jsonb_typeof(terms->'rest_days') is distinct from 'number'
    or jsonb_typeof(terms->'break_minutes') is distinct from 'number'
    or (terms->>'hours')::int not between 1 and 16 or (terms->>'rest_days')::int not between 0 and 6
    or (terms->>'break_minutes')::int not in (0,15,30,45,60,90,120)
    or terms->'identity' is distinct from 'true'::jsonb or terms->'health' is distinct from 'true'::jsonb
    or jsonb_typeof(terms->'thr') is distinct from 'boolean' or jsonb_typeof(terms->'insurance') is distinct from 'boolean'
    then raise exception 'Data pekerja dan hak belum lengkap.'; end if;
  payload := payload || jsonb_build_object('note',format(
    '%s jam kerja per hari, istirahat %s menit, libur %s hari per minggu. THR: %s. Jaminan sosial: %s.',
    terms->>'hours',terms->>'break_minutes',terms->>'rest_days',
    case when (terms->>'thr')::boolean then 'direncanakan' else 'perlu dibahas' end,
    case when (terms->>'insurance')::boolean then 'direncanakan' else 'perlu dibahas' end));
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,0));
  if exists(select 1 from private.entries where author=auth.uid() and request_id=request) then
    return public.seruma_snapshot();
  end if;
  perform private.seruma_action('agreement',payload);
  update private.entries set data=data || jsonb_build_object('terms',terms)
    where author=auth.uid() and request_id=request and kind='agreement' and status='draft';
  return public.seruma_snapshot();
end;
$$;
revoke all on function public.seruma_agreement(jsonb) from public,anon;
grant execute on function public.seruma_agreement(jsonb) to authenticated;

alter function public.seruma_action(text,jsonb) rename to seruma_action_v2;
alter function public.seruma_action_v2(text,jsonb) set schema private;
revoke all on function private.seruma_action_v2(text,jsonb) from public,anon,authenticated;
create function public.seruma_action(action text,payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path='' as $$
begin
  if action='agreement' and payload ? 'terms' then return public.seruma_agreement(payload); end if;
  return private.seruma_action_v2(action,payload);
end;
$$;
revoke all on function public.seruma_action(text,jsonb) from public,anon;
grant execute on function public.seruma_action(text,jsonb) to authenticated;
