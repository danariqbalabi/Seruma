import { PGlite } from '@electric-sql/pglite';
import { readFile } from 'node:fs/promises';
import assert from 'node:assert/strict';

const db = new PGlite();
const family = '74f1ea1b-b266-48ea-bcdc-dbe0c2263950';
const worker = 'fbc41595-3b39-49ea-8f88-e7c18a33e356';
const other = '827d60a9-fbbf-41e1-9690-e5cba840575d';
await db.exec(`
create role anon;
create role authenticated;
create schema auth;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$
select nullif(current_setting('request.jwt.claim.sub', true),'')::uuid $$;
insert into auth.users values ('${family}'),('${worker}'),('${other}');
`);
await db.exec(await readFile(new URL('../../supabase/migrations/202611260001_core.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270001_task_presets.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270002_decision_timestamps.sql', import.meta.url), 'utf8'));
await db.exec('set role authenticated');
async function as(user) { await db.query("select set_config('request.jwt.claim.sub',$1,false)", [user]); }
async function action(name, payload = {}) {
  return (await db.query('select public.seruma_action($1,$2::jsonb) as snapshot', [name, JSON.stringify(payload)])).rows[0].snapshot;
}
async function snapshot() { return (await db.query('select public.seruma_snapshot() as snapshot')).rows[0].snapshot; }
await as(family);
await action('create', {title:'Rumah uji'});
const code = (await action('invite')).invite;
await as(worker);
assert.ok((await action('join', {title:'00000000'})).error);
assert.equal((await action('join', {title:code})).family, false);
await as(other);
assert.deepEqual(await snapshot(), {});
assert.ok((await action('join',{title:code})).error);
await assert.rejects(db.query('select * from private.entries'), /permission denied/);
await as(family);
const taskPayload = {title:'Siapkan makan',date:'2026-11-27',slot:'Siang',request:crypto.randomUUID()};
const task = (await action('task',taskPayload)).entries[0];
assert.equal((await action('task',taskPayload)).entries.length, 1);
await assert.rejects(action('done',{id:task.id}), /peran atau status/);
const agreement = {title:'Bersih rumah',note:'Pagi dan siang',amount:1700000,date:'2026-11-27'};
await assert.rejects(action('agreement',{...agreement,birth:'2008-11-28'}), /minimal 18/);
const draft = (await action('agreement',{...agreement,birth:'2008-11-27'})).entries.find(row=>row.kind==='agreement');
await as(worker);
assert.ok(!(await snapshot()).entries.some(row=>row.id===draft.id));
assert.equal((await action('done',{id:task.id})).entries.find(row=>row.id===task.id).status, 'done');
await as(family);
await action('submit_agreement',{id:draft.id});
const payment = (await action('payment',{title:'Gaji',note:'Transfer',amount:1700000,date:'2026-11-27'})).entries.find(row=>row.kind==='payment');
await assert.rejects(action('confirm_payment',{id:payment.id}), /peran atau status/);
await as(worker);
assert.equal((await action('accept_agreement',{id:draft.id})).entries.find(row=>row.id===draft.id).status, 'active');
const accepted = (await snapshot()).entries.find(row=>row.id===draft.id);
assert.ok(accepted.data.submitted_at && accepted.data.agreed_at);
await action('dispute_payment',{id:payment.id,note:'Nominal berbeda'});
await action('message',{id:payment.id,note:'Bukti transfer sudah diperiksa'});
assert.equal((await action('resolve',{id:payment.id})).entries.find(row=>row.id===payment.id).status, 'discussion');
await as(family);
assert.equal((await action('resolve',{id:payment.id})).entries.find(row=>row.id===payment.id).status, 'resolved');
assert.ok((await snapshot()).entries.find(row=>row.id===payment.id).data.resolved_at);
const bundle = {preset:'Ada balita',date:'2026-11-27'};
async function preset(payload) {
  return (await db.query('select public.seruma_preset($1::jsonb) as snapshot', [JSON.stringify(payload)])).rows[0].snapshot;
}
assert.equal((await preset(bundle)).entries.filter(row=>row.kind==='task').length, 4);
assert.equal((await preset(bundle)).entries.filter(row=>row.kind==='task').length, 4);
await as(worker);
await assert.rejects(preset(bundle), /Hanya keluarga/);
await as(family);
await action('end');
await assert.rejects(action('task',taskPayload), /tidak aktif/);
assert.ok((await snapshot()).ended);
console.log('Lulus: isolasi, pairing, idempotensi, tanggal lahir, kesepakatan, upah, dan penutupan.');
await db.close();

