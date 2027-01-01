// Run from the repository root with @electric-sql/pglite 0.6.4 installed alongside this script.
// The entire database is in memory. No network connection or Supabase key is used.
import { PGlite } from '@electric-sql/pglite';
import fs from 'node:fs';

const db = new PGlite();
try {
  await db.exec(`
    create schema auth;
    create role anon;
    create role authenticated;
    create table auth.users(id uuid primary key);
    create function auth.uid() returns uuid language sql as $$
      select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
    $$;
    create table public.businesses(id uuid primary key,name text,owner_id uuid,status text);
    create table public.orders(id uuid primary key,business_id uuid,customer_id uuid,
      total numeric,status text,created_at timestamptz default now());
  `);
  await db.exec(fs.readFileSync('supabase/migrations/20270101122115_store_stamp_cards.sql', 'utf8'));
  await db.exec(fs.readFileSync('test/sql/stamp_cards.sql', 'utf8'));
  await db.exec(`
    set role authenticated;
    do $$ begin
      assert public.my_stamp_cards() = '[]'::jsonb;
      begin
        perform public.stamp_program(gen_random_uuid());
        assert false, 'Missing owner check';
      exception when sqlstate 'P0001' then null; end;
    end $$;
  `);
  console.log('Stamp cards, code handling and permissions passed.');
} finally {
  await db.close();
}
