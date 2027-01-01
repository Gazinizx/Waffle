-- Coordinate enforcement with release: earlier clients omit these declarations.
-- Existing users, email confirmation, sign-in and password resets are untouched.
create schema if not exists private;
create table private.registration_receipts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  registered_at timestamptz not null default clock_timestamp(),
  account_type text not null check (account_type in ('customer','business')),
  document_version text not null,
  notice_read boolean not null check (notice_read),
  transfer_read boolean not null check (transfer_read),
  terms_accepted boolean not null check (terms_accepted),
  business_accepted boolean not null,
  check (business_accepted = (account_type='business'))
);
alter table private.registration_receipts enable row level security;
revoke all on private.registration_receipts from public, anon, authenticated;

-- Only declarations are recorded. Neither attention nor a lawful basis for
-- international transfers can be established by a client-supplied boolean.
create function private.capture_registration_documents()
returns trigger language plpgsql security definer set search_path='' as $$
declare
  kind text := new.raw_user_meta_data->>'account_type';
  docs jsonb := new.raw_user_meta_data->'registration_documents';
  required jsonb := jsonb_build_object(
    'version','2027-01-01.1','notice_read',true,'transfer_read',true,'terms_accepted',true
  );
begin
  if kind='business' then
    required := required || jsonb_build_object('business_accepted',true);
  end if;
  if kind is null or kind not in ('customer','business') or docs is distinct from required then
    raise exception 'Güncel kayıt belgeleri tamamlanmalıdır.' using errcode='23514';
  end if;
  insert into private.registration_receipts (
    user_id,account_type,document_version,notice_read,transfer_read,terms_accepted,business_accepted
  ) values (new.id,kind,docs->>'version',true,true,true,kind='business');
  return new;
end $$;
revoke all on function private.capture_registration_documents() from public,anon,authenticated;
create trigger capture_registration_documents after insert on auth.users
  for each row execute function private.capture_registration_documents();
