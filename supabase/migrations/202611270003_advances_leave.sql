alter table private.entries drop constraint entries_kind_check;
alter table private.entries add constraint entries_kind_check check
  (kind in ('task','leave','agreement','payment','message','advance'));

alter function public.seruma_action(text,jsonb) set schema private;
revoke all on function private.seruma_action(text,jsonb) from authenticated, public, anon;

create function public.seruma_action(action text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  h private.households;
  item private.entries;
  advance private.entries;
  request uuid := (payload->>'request')::uuid;
  amount bigint;
  gross bigint;
  day date;
  note text := trim(coalesce(payload->>'note',''));
begin
  if action not in ('advance','accept_advance','decline_advance','offer_date','accept_date','decline_date')
     and not (action='payment' and payload ? 'advance_id') then
    return private.seruma_action(action,payload);
  end if;
  select * into h from private.households where (family_id=actor or worker_id=actor) and ended_at is null for update;
  if not found or h.worker_id is null then raise exception 'Hubungan kerja belum aktif.'; end if;
  if request is not null and exists (select 1 from private.entries where author=actor and request_id=request) then
    return public.seruma_snapshot();
  end if;
  if action='advance' and h.family_id=actor then
    amount := (payload->>'amount')::bigint;
    day := (payload->>'date')::date;
    if coalesce(amount,0) not between 1 and 1000000000 or day is null or length(note) not between 1 and 2000 then
      raise exception 'Lengkapi nominal, keterangan, dan tanggal potong.';
    end if;
    insert into private.entries(household_id,kind,status,data,author,request_id)
      values(h.id,'advance','pending',jsonb_build_object('amount',amount,'date',day,'note',note),actor,request);
  elsif action='payment' and h.family_id=actor then
    select * into advance from private.entries where household_id=h.id and id=(payload->>'advance_id')::uuid
      and kind='advance' and status='approved' for update;
    gross := (payload->>'amount')::bigint;
    amount := gross - (advance.data->>'amount')::bigint;
    if advance.id is null or gross is null or gross > 1000000000 or amount <= 0 or payload->>'title' is distinct from 'Gaji'
      or to_char((payload->>'date')::date,'YYYY-MM') is distinct from substr(advance.data->>'date',1,7) or request is null then
      raise exception 'Periksa bulan gaji, nominal, dan persetujuan kasbon.';
    end if;
    perform private.seruma_action('payment',payload || jsonb_build_object('amount',amount));
    update private.entries set data=data || jsonb_build_object('gross',gross,'deduction',advance.data->'amount','advance_id',advance.id)
      where author=actor and request_id=request;
    update private.entries set status='applied',updated_at=now() where id=advance.id;
  else
    select * into item from private.entries where household_id=h.id and id=(payload->>'id')::uuid for update;
    if item.kind='advance' and item.status='pending' and actor=h.worker_id and action in ('accept_advance','decline_advance') then
      update private.entries set status=case when action='accept_advance' then 'approved' else 'declined' end,updated_at=now() where id=item.id;
    elsif item.kind='leave' and item.status='pending' and actor=h.family_id and action='offer_date' then
      day := (payload->>'date')::date;
      if day is null or day=(item.data->>'date')::date then raise exception 'Pilih tanggal pengganti yang berbeda.'; end if;
      update private.entries set status='offered',data=data || jsonb_build_object('offer_date',day),updated_at=now() where id=item.id;
    elsif item.kind='leave' and item.status='offered' and actor=h.worker_id and action in ('accept_date','decline_date') then
      update private.entries set status=case when action='accept_date' then 'approved' else 'pending' end,
        data=case when action='accept_date' then data || jsonb_build_object('original_date',data->'date','date',data->'offer_date')
          else data - 'offer_date' end,updated_at=now() where id=item.id;
    else raise exception 'Aksi tidak tersedia untuk peran atau status ini.';
    end if;
  end if;
  return public.seruma_snapshot();
end;
$$;
revoke all on function public.seruma_action(text,jsonb) from public, anon;
grant execute on function public.seruma_action(text,jsonb) to authenticated;
