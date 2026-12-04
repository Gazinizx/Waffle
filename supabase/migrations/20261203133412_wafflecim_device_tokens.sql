create table public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null,
  platform text not null check (platform in ('android', 'ios')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint device_tokens_user_token_unique unique (user_id, token),
  constraint device_tokens_token_length check (char_length(token) between 32 and 4096)
);

alter table public.device_tokens enable row level security;

revoke all on table public.device_tokens from anon, authenticated;
grant select, insert, update, delete on table public.device_tokens to authenticated;
grant all on table public.device_tokens to service_role;

create policy "device_tokens_read_self"
on public.device_tokens
for select
to authenticated
using (user_id = (select auth.uid()));

create policy "device_tokens_insert_self"
on public.device_tokens
for insert
to authenticated
with check (user_id = (select auth.uid()));

create policy "device_tokens_update_self"
on public.device_tokens
for update
to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

create policy "device_tokens_delete_self"
on public.device_tokens
for delete
to authenticated
using (user_id = (select auth.uid()));

create index device_tokens_user_id_idx on public.device_tokens(user_id);
