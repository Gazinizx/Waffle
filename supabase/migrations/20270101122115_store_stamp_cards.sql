-- Independent of the retired points wallet. No backfill or automatic opt-in.
create schema if not exists private;
create table private.stamp_programs (
  business_id uuid primary key references public.businesses on delete cascade,
  enabled boolean not null,
  goal integer not null check (goal between 2 and 20),
  minimum numeric(8,2) not null check (minimum >= 0),
  reward text not null check (length(reward) between 2 and 80),
  enabled_since timestamptz not null default now()
);
create table private.stamp_balances (
  business_id uuid references private.stamp_programs on delete cascade,
  customer_id uuid references auth.users on delete cascade,
  progress int not null default 0 check(progress >= 0 and progress < goal),
  goal int not null, minimum numeric not null, reward text not null,
  last_stamp_at timestamptz,
  primary key(business_id,customer_id)
);
create index stamp_balances_customer on private.stamp_balances(customer_id);
create table private.stamp_rewards (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null, customer_id uuid not null,
  reward text not null, earned_at timestamptz not null default now(), used_at timestamptz,
  foreign key(business_id,customer_id) references private.stamp_balances on delete cascade
);
create index stamp_rewards_card on private.stamp_rewards(business_id,customer_id,used_at);
create table private.stamp_codes (
  business_id uuid references private.stamp_programs on delete cascade,
  customer_id uuid references auth.users on delete cascade,
  code text not null, reward_id uuid references private.stamp_rewards on delete cascade,
  issued_at timestamptz not null default now(), expires_at timestamptz not null,
  used_at timestamptz, primary key(business_id,customer_id), unique(business_id,code)
);
create index stamp_codes_customer on private.stamp_codes(customer_id);
create index stamp_codes_reward on private.stamp_codes(reward_id);
create table private.stamp_events (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null, customer_id uuid not null,
  order_id uuid unique, amount numeric not null, issued_at timestamptz not null default now(),
  foreign key(business_id,customer_id) references private.stamp_balances on delete cascade
);
create index stamp_events_card on private.stamp_events(business_id,customer_id);
alter table private.stamp_programs enable row level security;
alter table private.stamp_balances enable row level security;
alter table private.stamp_rewards enable row level security;
alter table private.stamp_codes enable row level security;
alter table private.stamp_events enable row level security;
revoke all on private.stamp_programs, private.stamp_balances, private.stamp_rewards,
 private.stamp_codes, private.stamp_events from public, anon, authenticated;

create function private.require_stamp_owner(b uuid) returns void
language plpgsql set search_path='' as $$
begin
  if not exists (select from public.businesses where id=b and owner_id=auth.uid() and status='active') then
    raise exception 'Bu mağaza için işlem yetkin yok.';
  end if;
end $$;

create function private.stamp_program(p_business_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
  perform private.require_stamp_owner(p_business_id);
  return coalesce((select jsonb_build_object('enabled',enabled,'goal',goal,'minimum',minimum,'reward',reward)
    from private.stamp_programs where business_id=p_business_id),
    jsonb_build_object('enabled',false,'goal',6,'minimum',0,'reward',''));
end $$;

create function private.save_stamp_program(p_business_id uuid,p_enabled boolean,p_goal int,p_reward text,p_minimum numeric)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
  perform private.require_stamp_owner(p_business_id);
  if p_enabled is null or p_goal is null or p_goal not between 2 and 20
    or coalesce(length(btrim(p_reward)),0) not between 2 and 80
    or p_minimum is null or p_minimum not between 0 and 999999.99 or p_minimum <> round(p_minimum,2)
  then raise exception 'Hedefi, ödülü ve tutarı kontrol et.'; end if;
  insert into private.stamp_programs as p (business_id,enabled,goal,minimum,reward)
    values (p_business_id,p_enabled,p_goal,p_minimum,btrim(p_reward))
  on conflict (business_id) do update set enabled=excluded.enabled, goal=excluded.goal,
    minimum=excluded.minimum,reward=excluded.reward,
    enabled_since=case when not p.enabled and excluded.enabled then now() else p.enabled_since end;
  return private.stamp_program(p_business_id);
end $$;

-- A partial card keeps its original promise until it earns a reward.
create view private.stamp_terms with (security_invoker=true) as
select p.business_id,c.customer_id,p.enabled,coalesce(c.progress,0) progress,
  case when c.progress>0 then c.goal else p.goal end goal,
  case when c.progress>0 then c.minimum else p.minimum end minimum,
  case when c.progress>0 then c.reward else p.reward end reward,c.last_stamp_at
from private.stamp_programs p left join private.stamp_balances c using(business_id);
revoke all on private.stamp_terms from public,anon,authenticated;

create function private.my_stamp_cards(p_business_id uuid default null) returns jsonb
language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(card order by last_stamp_at desc nulls last,name),'[]') from (
    select b.name,c.last_stamp_at,jsonb_build_object(
      'business_id',b.id,'name',b.name,'enabled',p.enabled,'progress',coalesce(c.progress,0),
      'goal',coalesce(c.goal,p.goal),'minimum',coalesce(c.minimum,p.minimum),
      'reward',coalesce(c.reward,p.reward),'last_stamp_at',c.last_stamp_at,
      'rewards',coalesce(r.available,'[]')) card
    from private.stamp_programs p join public.businesses b on b.id=p.business_id
    left join private.stamp_terms c on c.business_id=b.id and c.customer_id=auth.uid()
    left join lateral (select jsonb_agg(jsonb_build_object('id',id,'reward',reward) order by earned_at) available
      from private.stamp_rewards where business_id=b.id and customer_id=auth.uid() and used_at is null) r on true
    where auth.uid() is not null and b.status='active' and b.owner_id is distinct from auth.uid()
      and (p_business_id is null or p_business_id=b.id) and (p.enabled or c.progress>0 or r.available is not null)
  ) cards
$$;

create function private.add_stamp(b uuid,u uuid,paid numeric,oid uuid) returns jsonb
language plpgsql set search_path='' as $$
declare
  p private.stamp_programs; c private.stamp_balances; earned boolean;
begin
  select * into p from private.stamp_programs where business_id=b and enabled for share;
  if not found or u is null or paid is null or paid<=0 or paid::text in ('NaN','Infinity')
    or not exists(select from public.businesses where id=b and status='active' and owner_id is distinct from u)
  then return null; end if;
  if paid<p.minimum and not exists(select from private.stamp_balances
    where business_id=b and customer_id=u and progress>0) then return null; end if;
  insert into private.stamp_balances(business_id,customer_id,goal,reward,minimum)
    values(b,u,p.goal,p.reward,p.minimum) on conflict do nothing;
  select * into strict c from private.stamp_balances where business_id=b and customer_id=u for update;
  if c.progress=0 then c.goal:=p.goal; c.minimum:=p.minimum; c.reward:=p.reward; end if;
  if paid<c.minimum then return null; end if;
  insert into private.stamp_events(business_id,customer_id,order_id,amount) values(b,u,oid,paid)
    on conflict(order_id) do nothing;
  if not found then return null; end if;
  earned:=c.progress+1=c.goal;
  c.progress:=case when earned then 0 else c.progress+1 end;
  update private.stamp_balances set progress=c.progress,goal=c.goal,reward=c.reward,minimum=c.minimum,
    last_stamp_at=now() where business_id=b and customer_id=u;
  if earned then
    insert into private.stamp_rewards(business_id,customer_id,reward) values(b,u,c.reward);
  end if;
  return jsonb_build_object('action','stamp','earned',earned,'progress',c.progress,'goal',c.goal,'reward',c.reward);
end $$;

create function private.stamp_completed_order() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if exists(select from private.stamp_programs where business_id=new.business_id and enabled and enabled_since<=new.created_at) then
    perform private.add_stamp(new.business_id,new.customer_id,new.total,new.id);
  end if;
  return new;
end $$;
create trigger stamp_completed_order after update of status on public.orders
  for each row when (new.status='completed' and old.status is distinct from new.status)
  execute function private.stamp_completed_order();

create function private.issue_stamp_code(p_business_id uuid,p_reward_id uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  u uuid:=auth.uid(); next_code text; until_time timestamptz:=clock_timestamp()+interval '5 minutes';
begin
  if u is null or not exists(select from public.businesses b join private.stamp_programs p on p.business_id=b.id
    where b.id=p_business_id and b.owner_id is distinct from u and b.status='active'
      and (p.enabled or p_reward_id is not null))
  then raise exception 'Bu mağazada şu anda kod oluşturulamıyor.'; end if;
  if p_reward_id is not null and not exists(select from private.stamp_rewards where id=p_reward_id
    and business_id=p_business_id and customer_id=u and used_at is null)
  then raise exception 'Bu ödül artık kullanılamıyor.'; end if;
  for attempt in 1..5 loop
    next_code:=lpad((('x'||left(gen_random_uuid()::text,8))::bit(32)::bigint % 100000000)::text,8,'0');
    begin
      insert into private.stamp_codes as old_code(business_id,customer_id,code,reward_id,expires_at)
      values(p_business_id,u,next_code,p_reward_id,until_time)
      on conflict(business_id,customer_id) do update set code=excluded.code,reward_id=excluded.reward_id,
        issued_at=clock_timestamp(),expires_at=excluded.expires_at,used_at=null
      where old_code.code<>excluded.code;
      if found then return jsonb_build_object('code',next_code,'expires_at',until_time); end if;
    exception when unique_violation then null;
    end;
  end loop;
  raise exception 'Yeni kod alınamadı. Tekrar dene.';
end $$;

create function private.stamp_code_status(p_business_id uuid,p_code text)
returns text language sql stable security definer set search_path='' as $$
  select coalesce((select case when used_at is not null then 'used'
    when expires_at>now() then 'pending' else 'expired' end from private.stamp_codes
    where auth.uid() is not null and business_id=p_business_id and customer_id=auth.uid() and code=p_code),'expired')
$$;

create function private.inspect_stamp_code(p_business_id uuid,p_code text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  result jsonb;
begin
  perform private.require_stamp_owner(p_business_id);
  select jsonb_build_object('action',case when k.reward_id is null then 'stamp' else 'redeem' end,
    'reward',coalesce(r.reward,c.reward,p.reward),'goal',coalesce(c.goal,p.goal),
    'minimum',coalesce(c.minimum,p.minimum),'progress',coalesce(c.progress,0))
  into result from private.stamp_codes k join private.stamp_programs p using(business_id)
  left join private.stamp_terms c on c.business_id=k.business_id and c.customer_id=k.customer_id
  left join private.stamp_rewards r on r.id=k.reward_id and r.business_id=k.business_id
    and r.customer_id=k.customer_id and r.used_at is null
  where k.business_id=p_business_id and k.code=p_code and k.used_at is null
    and k.expires_at>clock_timestamp() and k.customer_id<>auth.uid()
    and ((k.reward_id is null and p.enabled and k.issued_at>=p.enabled_since) or r.id is not null);
  if result is null then raise exception 'Kod geçersiz, kullanılmış veya süresi dolmuş.'; end if;
  return result;
end $$;

create function private.use_stamp_code(p_business_id uuid,p_code text,p_amount numeric)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  k private.stamp_codes; result jsonb;
begin
  perform private.require_stamp_owner(p_business_id);
  select * into k from private.stamp_codes where business_id=p_business_id and code=p_code for update;
  if not found then raise exception 'Kod geçersiz veya süresi dolmuş.'; end if;
  result:=private.inspect_stamp_code(p_business_id,p_code);
  if k.reward_id is null then
    if p_amount is null or p_amount<=0 or p_amount>999999.99 or p_amount<>round(p_amount,2)
    then raise exception 'Geçerli bir alışveriş tutarı gir.'; end if;
    result:=private.add_stamp(p_business_id,k.customer_id,p_amount,null);
    if result is null then raise exception 'Kart kapalı veya alışveriş tutarı yetersiz.'; end if;
  else
    if p_amount is distinct from 0 then raise exception 'Ödül teslimi için kodu tekrar kontrol et.'; end if;
    update private.stamp_rewards set used_at=clock_timestamp()
      where id=k.reward_id and customer_id=k.customer_id and business_id=p_business_id and used_at is null;
    if not found then raise exception 'Bu ödül daha önce kullanılmış.'; end if;
    result:=result||jsonb_build_object('earned',false);
  end if;
  update private.stamp_codes set used_at=clock_timestamp() where business_id=p_business_id and customer_id=k.customer_id;
  return result;
end $$;

revoke all on function private.require_stamp_owner(uuid),
  private.add_stamp(uuid,uuid,numeric,uuid),private.stamp_completed_order() from public,anon,authenticated;
grant usage on schema private to authenticated;
revoke all on function private.stamp_program(uuid),private.save_stamp_program(uuid,boolean,int,text,numeric),
  private.my_stamp_cards(uuid),private.issue_stamp_code(uuid,uuid),private.stamp_code_status(uuid,text),
  private.inspect_stamp_code(uuid,text),private.use_stamp_code(uuid,text,numeric) from public,anon;
grant execute on function private.stamp_program(uuid),private.save_stamp_program(uuid,boolean,int,text,numeric),
  private.my_stamp_cards(uuid),private.issue_stamp_code(uuid,uuid),private.stamp_code_status(uuid,text),
  private.inspect_stamp_code(uuid,text),private.use_stamp_code(uuid,text,numeric) to authenticated;

-- Only invoker wrappers are exposed through PostgREST.
create function public.stamp_program(p_business_id uuid) returns jsonb
language sql security invoker set search_path='' as $$
  select private.stamp_program(p_business_id)
$$;

create function public.save_stamp_program(p_business_id uuid,p_enabled boolean,p_goal int,p_reward text,p_minimum numeric)
returns jsonb
language sql security invoker set search_path='' as $$
  select private.save_stamp_program(p_business_id,p_enabled,p_goal,p_reward,p_minimum)
$$;

create function public.my_stamp_cards(p_business_id uuid default null) returns jsonb
language sql stable security invoker set search_path='' as $$
  select private.my_stamp_cards(p_business_id)
$$;

create function public.issue_stamp_code(p_business_id uuid,p_reward_id uuid default null)
returns jsonb
language sql security invoker set search_path='' as $$
  select private.issue_stamp_code(p_business_id,p_reward_id)
$$;

create function public.stamp_code_status(p_business_id uuid,p_code text)
returns text
language sql stable security invoker set search_path='' as $$
  select private.stamp_code_status(p_business_id,p_code)
$$;

create function public.inspect_stamp_code(p_business_id uuid,p_code text)
returns jsonb
language sql security invoker set search_path='' as $$
  select private.inspect_stamp_code(p_business_id,p_code)
$$;

create function public.use_stamp_code(p_business_id uuid,p_code text,p_amount numeric)
returns jsonb
language sql security invoker set search_path='' as $$
  select private.use_stamp_code(p_business_id,p_code,p_amount)
$$;

revoke all on function public.stamp_program(uuid),public.save_stamp_program(uuid,boolean,int,text,numeric),
  public.my_stamp_cards(uuid),public.issue_stamp_code(uuid,uuid),public.stamp_code_status(uuid,text),
  public.inspect_stamp_code(uuid,text),public.use_stamp_code(uuid,text,numeric) from public,anon;
grant execute on function public.stamp_program(uuid),public.save_stamp_program(uuid,boolean,int,text,numeric),
  public.my_stamp_cards(uuid),public.issue_stamp_code(uuid,uuid),public.stamp_code_status(uuid,text),
  public.inspect_stamp_code(uuid,text),public.use_stamp_code(uuid,text,numeric) to authenticated;
