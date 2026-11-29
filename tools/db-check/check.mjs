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
await db.exec(await readFile(new URL('../../supabase/migrations/202611270003_advances_leave.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270004_agreement_terms.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270005_task_series.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270006_relationship_history.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270007_proofs.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270008_document_audit.sql', import.meta.url), 'utf8'));
await db.exec(await readFile(new URL('../../supabase/migrations/202611270009_invite.sql', import.meta.url), 'utf8'));
await db.exec('set role authenticated');
async function as(user) { await db.query("select set_config('request.jwt.claim.sub',$1,false)", [user]); }
async function action(name, payload = {}) {
  return (await db.query('select public.seruma_action($1,$2::jsonb) as snapshot', [name, JSON.stringify(payload)])).rows[0].snapshot;
}
async function snapshot() { return (await db.query('select public.seruma_snapshot() as snapshot')).rows[0].snapshot; }
await as(family);
await action('create', {title:'Rumah uji'});
const code = (await action('invite')).invite;
assert.match(code,/^[A-Z2-9]{6}$/);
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
const terms={hours:8,rest_days:1,break_minutes:60,identity:true,health:true,thr:true,insurance:true};
const agreement = {request:crypto.randomUUID(),terms,title:'Bersih rumah',note:'Pagi dan siang',amount:1700000,date:'2026-11-27'};
await assert.rejects(action('agreement',{...agreement,birth:'2008-11-28'}), /minimal 18/);
const draft = (await action('agreement',{...agreement,birth:'2008-11-27'})).entries.find(row=>row.kind==='agreement');
assert.equal(draft.data.terms.break_minutes,60);
await assert.rejects(action('agreement',{...agreement,birth:'1990-01-01',terms:{...terms,hours:99}}));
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
async function proof(id,bytes=null){return (await db.query('select public.seruma_proof($1,$2) as data',[id,bytes])).rows[0].data;}
const image=Buffer.from([255,216,255,217]).toString('base64');
await assert.rejects(proof(task.id,image));
await as(worker);
assert.ok((await proof(task.id,image)).expires_at);
await as(family);
assert.equal((await proof(task.id)).image,image);
await as(other);
await assert.rejects(proof(task.id));
await as(family);
const bundle = {preset:'Ada balita',date:'2026-11-27'};
async function preset(payload) {
  return (await db.query('select public.seruma_preset($1::jsonb) as snapshot', [JSON.stringify(payload)])).rows[0].snapshot;
}
assert.equal((await preset(bundle)).entries.filter(row=>row.kind==='task').length, 4);
assert.equal((await preset(bundle)).entries.filter(row=>row.kind==='task').length, 4);
await as(worker);
await assert.rejects(preset(bundle), /Hanya keluarga/);
await as(family);
const cash = (await action('advance',{amount:100000,date:'2026-11-29',note:'Kasbon November'})).entries.find(r=>r.kind==='advance');
await assert.rejects(action('accept_advance',{id:cash.id}));
const salary = {title:'Gaji',amount:2000000,date:'2026-11-29',note:'Tunai',advance_id:cash.id,request:crypto.randomUUID()};
await assert.rejects(action('payment',salary));
await as(worker);
await action('accept_advance',{id:cash.id});
const leave = (await action('leave',{date:'2026-11-28',note:'Keperluan keluarga'})).entries.find(r=>r.kind==='leave');
await as(family);
await action('offer_date',{id:leave.id,date:'2026-11-29'});
await assert.rejects(action('accept_date',{id:leave.id}));
const paid=(await action('payment',salary)).entries.find(r=>r.data.advance_id===cash.id);
assert.equal(paid.data.amount,1900000);
assert.equal((await action('payment',salary)).entries.filter(r=>r.data.advance_id===cash.id).length,1);
await assert.rejects(action('payment',{...salary,request:crypto.randomUUID()}));
await as(worker);
assert.equal((await action('accept_date',{id:leave.id})).entries.find(r=>r.id===leave.id).data.date,'2026-11-29');
await as(family);
const series={title:'Rawat tanaman',date:'2026-12-30',slot:'Pagi',repeat:'Mingguan selama 4 minggu',request:crypto.randomUUID()};
async function repeatTasks() {
 return (await db.query('select public.seruma_task_series($1::jsonb) as snapshot',[JSON.stringify(series)])).rows[0].snapshot.entries.filter(r=>r.data.series===series.request);
}
assert.deepEqual((await repeatTasks()).map(r=>r.data.date).sort(),['2026-12-30','2027-01-06','2027-01-13','2027-01-20']);
assert.equal((await repeatTasks()).length,4);
await as(worker);
await assert.rejects(repeatTasks());
await as(family);
await action('end');
await assert.rejects(action('task',taskPayload), /tidak aktif/);
assert.ok((await snapshot()).ended);
const issued=(await db.query('select public.seruma_document($1) as d',[payment.id])).rows[0].d;
assert.match(issued.code,/^[0-9a-f]{64}$/);
const canonical = async (document) =>
  (await db.query('select ($1::jsonb)::text as canonical', [JSON.stringify(document)])).rows[0].canonical;
const digest = async (document) =>
  Buffer.from(await crypto.subtle.digest('SHA-256', Buffer.from(await canonical(document), 'utf8'))).toString('hex');
assert.equal(await digest(issued.snapshot), issued.code);
const edited = structuredClone(issued.snapshot);
edited.entry.data.amount += 1;
assert.notEqual(await digest(edited), issued.code);
assert.equal(issued.snapshot.messages.length,1);
async function verify(){return (await db.query('select public.seruma_verify($1) as d',[issued.code])).rows[0].d;}
await as(worker);
assert.deepEqual(await verify(),issued.snapshot);
await as(other);
assert.equal(await verify(),null);
await assert.rejects(db.query('select public.seruma_document($1)',[payment.id]));
await as(family);
const oldId=(await snapshot()).id;
const replacement=await action('create',{title:'Rumah baru'});
assert.notEqual(replacement.id,oldId);
assert.equal(replacement.entries.length,0);
async function archives() { return (await db.query('select public.seruma_archives() as data')).rows[0].data; }
assert.equal((await archives())[0].id,oldId);
await as(other);
assert.deepEqual(await archives(),[]);
await as(worker);
assert.equal((await archives())[0].id,oldId);
console.log('Lulus: isolasi, pairing, idempotensi, tanggal lahir, kesepakatan, upah, dan penutupan.');
await db.close();

