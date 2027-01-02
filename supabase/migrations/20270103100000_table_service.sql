-- Owner-only table service. Separate from online orders, payments and loyalty.
create table private.service_tables(
 id uuid primary key default gen_random_uuid(),
 business_id uuid not null references public.businesses on delete cascade,
 name text not null check(length(name) between 1 and 36),
 version int not null default 0,
 opened_at timestamptz, guests int not null default 0 check(guests between 0 and 99),
 stage text not null default 'free' check(stage in ('free','open','preparing','served','bill')),
 note text not null default '' check(length(note)<=240),
 items jsonb not null default '[]', total numeric(12,2) not null default 0
);
create unique index service_table_names on private.service_tables(business_id,lower(name));
create table private.service_receipts(
 id uuid primary key default gen_random_uuid(),
 business_id uuid not null references public.businesses on delete cascade,
 ticket jsonb not null, closed_at timestamptz not null default now()
);
create index service_receipt_history on private.service_receipts(business_id,closed_at desc);
alter table private.service_tables enable row level security;
alter table private.service_receipts enable row level security;
revoke all on private.service_tables,private.service_receipts from public,anon,authenticated;
create policy "RPC only" on private.service_tables as restrictive for all using(false) with check(false);
create policy "RPC only" on private.service_receipts as restrictive for all using(false) with check(false);

create function private.table_service(p_shop uuid,p_action text,p_data jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 t private.service_tables; line jsonb; product uuid; qty int; title text; price_each numeric;
 lines jsonb:='[]'; amount numeric:=0; state text; people int;
begin
 perform 1 from public.businesses where id=p_shop and owner_id=auth.uid() and status='active' for share;
 if not found then raise exception 'Aktif işletme sahibi gerekli.'; end if;
 if p_action='create' then
   if nullif(btrim(p_data->>'name'),'') is null then raise exception 'Masa adı gerekli.'; end if;
   insert into private.service_tables(business_id,name) values(p_shop,btrim(p_data->>'name'));
 elsif p_action in ('save','close','remove') then
   select * into t from private.service_tables where business_id=p_shop and id=(p_data->>'id')::uuid for update;
   if not found or t.version is distinct from (p_data->>'version')::int then
     raise exception 'Masa değişti. Listeyi yenileyip tekrar açın.';
   end if;
   if p_action='remove' then
     if t.stage<>'free' then raise exception 'Önce hesabı kapatın.'; end if;
     delete from private.service_tables where id=t.id;
   elsif p_action='close' then
     if t.stage='free' then raise exception 'Masa zaten boş.'; end if;
     insert into private.service_receipts(business_id,ticket) values(p_shop,to_jsonb(t));
     update private.service_tables set stage='free',items='[]',total=0,note='',guests=0,opened_at=null,version=version+1 where id=t.id;
   else
     state:=p_data->>'stage'; people:=(p_data->>'guests')::int;
     if state is null or state not in ('open','preparing','served','bill') or people is null or people not between 1 and 99
       or jsonb_typeof(p_data->'items') is distinct from 'array' or jsonb_array_length(p_data->'items')>100 then
       raise exception 'Masa bilgilerini kontrol edin.';
     end if;
     for line in select value from jsonb_array_elements(p_data->'items') loop
       product:=(line->>'id')::uuid; qty:=(line->>'qty')::int;
       if qty is null or qty not between 1 and 99 or product is null or lines @> jsonb_build_array(jsonb_build_object('id',product)) then
         raise exception 'Ürün veya adet geçersiz.';
       end if;
       select x->>'name',(x->>'price')::numeric into title,price_each from jsonb_array_elements(t.items) x where x->>'id'=product::text;
       if not found then
         select p.name,p.price into title,price_each from public.products p where p.business_id=p_shop and p.id=product and p.is_available;
       end if;
       if price_each is null or price_each<0 then raise exception 'Ürün satışa kapalı veya bulunamadı.'; end if;
       amount:=amount+price_each*qty;
       lines:=lines||jsonb_build_object('id',product,'qty',qty,'price',price_each,'name',title);
     end loop;
     update private.service_tables set stage=state,guests=people,note=btrim(coalesce(p_data->>'note','')),
       items=lines,total=amount,opened_at=coalesce(opened_at,now()),version=version+1 where id=t.id;
   end if;
 elsif p_action is distinct from 'list' then raise exception 'Geçersiz işlem.';
 end if;
 return jsonb_build_object(
 'packages',(select count(*) from public.orders o where o.business_id=p_shop and o.status not in ('completed','cancelled','rejected')),
 'pending',(select count(*) from public.orders o where o.business_id=p_shop and o.status='pending'),
 'tables',coalesce((select jsonb_agg(to_jsonb(s) order by length(s.name),s.name) from private.service_tables s where s.business_id=p_shop),'[]'),
 'recent',coalesce((select jsonb_agg(r order by r.closed_at desc) from (select ticket->>'name' as name,(ticket->>'total')::numeric as total,closed_at from private.service_receipts where business_id=p_shop order by closed_at desc limit 10) r),'[]'));
end $$;
create function public.table_service(p_shop uuid,p_action text,p_data jsonb default '{}')
returns jsonb language sql security invoker set search_path='' as $$
 select private.table_service(p_shop,p_action,p_data)
$$;
revoke all on function private.table_service(uuid,text,jsonb),public.table_service(uuid,text,jsonb) from public,anon;
grant usage on schema private to authenticated;
grant execute on function private.table_service(uuid,text,jsonb),public.table_service(uuid,text,jsonb) to authenticated;
