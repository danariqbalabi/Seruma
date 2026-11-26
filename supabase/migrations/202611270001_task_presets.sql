create function public.seruma_preset(payload jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  h private.households;
  day date := (payload->>'date')::date;
  preset text := payload->>'preset';
  tasks jsonb;
begin
  if actor is null then raise exception 'Silakan masuk kembali.'; end if;
  select * into h from private.households where family_id = actor and ended_at is null for update;
  if not found then raise exception 'Hanya keluarga yang bisa menerapkan paket tugas.'; end if;
  if day is null then raise exception 'Pilih tanggal tugas.'; end if;
  tasks := case preset
    when 'Rumah tangga umum' then '[["Rapikan ruang bersama","Pagi"],["Siapkan makan siang","Siang"],["Cuci peralatan makan","Sore"]]'::jsonb
    when 'Ada balita' then '[["Rapikan area bermain","Pagi"],["Siapkan makan siang","Siang"],["Cuci perlengkapan makan","Sore"]]'::jsonb
    when 'Rawat lansia' then '[["Rapikan ruang istirahat","Pagi"],["Siapkan makan siang","Siang"],["Rapikan peralatan harian","Sore"]]'::jsonb
    when 'Pulang-pergi harian' then '[["Bersihkan ruang bersama","Pagi"],["Cuci peralatan makan","Siang"],["Rapikan perlengkapan kerja","Sore"]]'::jsonb
    else null end;
  if tasks is null then raise exception 'Paket tugas tidak tersedia.'; end if;
  insert into private.entries (household_id,kind,status,author,data)
  select h.id,'task','todo',actor,jsonb_build_object('title',t->>0,'slot',t->>1,'date',day)
  from jsonb_array_elements(tasks) as t
  where not exists (
    select 1 from private.entries e
    where e.household_id=h.id and e.kind='task' and e.data->>'date'=day::text
      and e.data->>'title'=t->>0 and e.data->>'slot'=t->>1
  );
  return public.seruma_snapshot();
end;
$$;

revoke all on function public.seruma_preset(jsonb) from public, anon;
grant execute on function public.seruma_preset(jsonb) to authenticated;
