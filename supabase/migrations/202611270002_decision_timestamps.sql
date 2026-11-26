create function private.stamp_decisions() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.kind = 'agreement' and old.status = 'draft' and new.status = 'pending' then
    new.data := new.data || jsonb_build_object('submitted_at', now());
  elsif new.kind = 'agreement' and old.status = 'pending' and new.status = 'active' then
    new.data := new.data || jsonb_build_object('agreed_at', now());
  elsif new.kind = 'payment' and old.status = 'recorded' and new.status = 'confirmed' then
    new.data := new.data || jsonb_build_object('confirmed_at', now());
  elsif new.kind = 'payment' and old.status = 'discussion' and new.status = 'resolved' then
    new.data := new.data || jsonb_build_object('resolved_at', now());
  end if;
  return new;
end;
$$;

revoke all on function private.stamp_decisions() from public;
create trigger stamp_decisions before update on private.entries
for each row execute function private.stamp_decisions();
