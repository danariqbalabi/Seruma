-- Generate six unambiguous characters for new invitations. Existing codes keep their expiry.
create function private.new_invite() returns trigger language plpgsql set search_path='' as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  entropy bytea;
  candidate text;
begin
  loop
    entropy := uuid_send(gen_random_uuid());
    select string_agg(substr(alphabet,1+(get_byte(entropy,i)%32),1),'' order by i)
      into candidate from generate_series(0,5) i;
    exit when not exists(select from private.households where invite=candidate);
  end loop;
  new.invite := candidate;
  return new;
end;
$$;
create trigger six_character_invite before update of invite on private.households
for each row when(new.invite is not null and new.invite is distinct from old.invite)
execute function private.new_invite();
