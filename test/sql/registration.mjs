// Run from repository root with @electric-sql/pglite 0.6.4. In-memory fixtures only.
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const db = new PGlite();
try {
  await db.exec(`create role anon; create role authenticated; create schema auth;
    create table auth.users(id uuid primary key default gen_random_uuid(),raw_user_meta_data jsonb);
    insert into auth.users default values;`);
  await db.exec(readFileSync('supabase/migrations/20270101160425_registration_documents.sql','utf8'));
  const {version}=JSON.parse(readFileSync('assets/legal/registration-v1.json','utf8'));
  const customer={version,notice_read:true,transfer_read:true,terms_accepted:true};
  const signup=(account_type,registration_documents)=>db.query(
    'insert into auth.users(raw_user_meta_data) values($1) returning id',
    [JSON.stringify({account_type,registration_documents})]);
  for(const invalid of [undefined,null,{}, {...customer,version:'old'}, {...customer,notice_read:false},
      {...customer,transfer_read:false},{...customer,terms_accepted:'true'}, {...customer,terms_accepted:false}])
    await assert.rejects(signup('customer',invalid),{code:'23514'});
  await assert.rejects(signup('business',customer),{code:'23514'});
  await assert.rejects(signup('other',customer),{code:'23514'});
  await signup('customer',customer);
  await signup('business',{...customer,business_accepted:true});
  await db.exec("update auth.users set raw_user_meta_data='{}'");
  assert.equal((await db.query('select * from auth.users')).rows.length,3);
  const receipts=(await db.query('select * from private.registration_receipts order by account_type')).rows;
  assert.deepEqual(receipts.map(r=>r.business_accepted),[true,false]);
  assert.ok(receipts.every(r=>r.registered_at && r.document_version===version));
  await db.exec('set role authenticated');
  await assert.rejects(db.exec('delete from private.registration_receipts'),{code:'42501'});
  await db.exec('reset role;delete from auth.users');
  assert.equal((await db.query('select * from private.registration_receipts')).rows.length,0);
  console.log('Registration SQL checks passed');
} finally {await db.close();}
