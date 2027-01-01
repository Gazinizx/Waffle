-- Run only against isolated fixtures after the migration, never a live shop.
begin;
do $$
declare
  owner_a uuid:=gen_random_uuid(); owner_b uuid:=gen_random_uuid();
  customer uuid:=gen_random_uuid(); other_customer uuid:=gen_random_uuid();
  shop uuid:=gen_random_uuid(); other uuid:=gen_random_uuid();
  online uuid:=gen_random_uuid(); cheap uuid:=gen_random_uuid();
  code_a text; code_b text; reward_id uuid; card jsonb;
begin
  insert into auth.users(id) values(owner_a),(owner_b),(customer),(other_customer);
  insert into public.businesses(id,name,owner_id,status) values(shop,'Tatlıcı',owner_a,'active'),(other,'Kafe',owner_b,'active');
  assert not has_function_privilege('anon','public.issue_stamp_code(uuid,uuid)','EXECUTE');
  assert not has_function_privilege('authenticated','private.add_stamp(uuid,uuid,numeric,uuid)','EXECUTE');
  assert not has_table_privilege('authenticated','private.stamp_codes','SELECT');
  perform set_config('request.jwt.claim.sub',owner_a::text,true);
  assert public.stamp_program(shop)->>'enabled'='false';
  perform public.save_stamp_program(shop,true,2,'Waffle',100);
  perform set_config('request.jwt.claim.sub',owner_b::text,true);
  perform public.save_stamp_program(other,true,5,'Kahve',10);
  begin
    perform public.save_stamp_program(shop,false,3,'Kahve',0);
    assert false,'another shop changed the card';
  exception when sqlstate 'P0001' then null; end;
  perform set_config('request.jwt.claim.sub',customer::text,true);
  assert jsonb_array_length(public.my_stamp_cards())=2;
  code_a:=public.issue_stamp_code(shop,null)->>'code';
  assert code_a ~ '^[0-9]{8}$';
  code_b:=public.issue_stamp_code(shop,null)->>'code';
  assert public.stamp_code_status(shop,code_a)='expired';
  assert public.stamp_code_status(shop,code_b)='pending';
  perform set_config('request.jwt.claim.sub',owner_b::text,true);
  begin
    perform public.use_stamp_code(shop,code_b,120);
    assert false,'foreign merchant awarded a stamp';
  exception when sqlstate 'P0001' then null; end;
  perform set_config('request.jwt.claim.sub',owner_a::text,true);
  begin
    perform public.use_stamp_code(shop,code_b,99);
    assert false,'insufficient payment';
  exception when sqlstate 'P0001' then null; end;
  assert public.use_stamp_code(shop,code_b,100)->>'progress'='1';
  begin
    perform public.use_stamp_code(shop,code_b,100);
    assert false,'replayed code';
  exception when sqlstate 'P0001' then null; end;
  perform public.save_stamp_program(shop,true,3,'Pasta',250);
  perform set_config('request.jwt.claim.sub',customer::text,true);
  assert public.stamp_code_status(shop,code_b)='used';
  assert public.my_stamp_cards(shop)->0->>'reward'='Waffle';
  assert public.my_stamp_cards(other)->0->>'progress'='0';
  insert into public.orders(id,business_id,customer_id,total,status) values
    (online,shop,customer,100,'pending'),(cheap,shop,customer,99,'pending');
  update public.orders set status='completed' where id=cheap;
  assert public.my_stamp_cards(shop)->0->>'progress'='1';
  update public.orders set status='completed' where id=online;
  update public.orders set status='completed' where id=online;
  assert private.add_stamp(shop,customer,500,online) is null;
  card:=public.my_stamp_cards(shop)->0;
  assert card->>'progress'='0' and card->>'reward'='Pasta';
  assert jsonb_array_length(card->'rewards')=1 and card->'rewards'->0->>'reward'='Waffle';
  reward_id:=(card->'rewards'->0->>'id')::uuid;
  perform set_config('request.jwt.claim.sub',other_customer::text,true);
  begin
    perform public.issue_stamp_code(shop,reward_id);
    assert false,'reward theft';
  exception when sqlstate 'P0001' then null; end;
  perform set_config('request.jwt.claim.sub',owner_a::text,true);
  perform public.save_stamp_program(shop,false,3,'Pasta',250);
  perform set_config('request.jwt.claim.sub',customer::text,true);
  begin
    perform public.issue_stamp_code(shop,null);
    assert false,'stamp while paused';
  exception when sqlstate 'P0001' then null; end;
  code_a:=public.issue_stamp_code(shop,reward_id)->>'code';
  update private.stamp_codes set expires_at=now()-interval '1 second' where business_id=shop;
  assert public.stamp_code_status(shop,code_a)='expired';
  code_b:=public.issue_stamp_code(shop,reward_id)->>'code';
  perform set_config('request.jwt.claim.sub',owner_a::text,true);
  assert public.inspect_stamp_code(shop,code_b)->>'action'='redeem';
  assert public.use_stamp_code(shop,code_b,0)->>'reward'='Waffle';
  perform set_config('request.jwt.claim.sub',customer::text,true);
  assert public.my_stamp_cards(shop)='[]'::jsonb;
  begin
    perform public.issue_stamp_code(shop,reward_id);
    assert false,'double redemption';
  exception when sqlstate 'P0001' then null; end;
end $$;
rollback;
