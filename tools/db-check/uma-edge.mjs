import assert from 'node:assert/strict';

const env = new Map([
  ['GEMINI_API_KEY', 'synthetic-test-key'],
  ['SUPABASE_URL', 'https://supabase.invalid'],
  ['SUPABASE_ANON_KEY', 'synthetic-publishable-key'],
]);
let handler;
let upstreamCalls = [];
let modelDraft;
let database = {};
let databaseStatus = 200;
const failedModels = new Set();
const requestedModels = [];

globalThis.Deno = { env: { get: (key) => env.get(key) }, serve: (fn) => { handler = fn; } };
globalThis.fetch = async (url, options) => {
  if (new URL(url).hostname === 'supabase.invalid') {
    assert.equal(options.headers.Authorization, 'Bearer synthetic-session');
    return Response.json(database, { status: databaseStatus });
  }
  assert.equal(new URL(url).hostname, 'generativelanguage.googleapis.com');
  assert.equal(options.headers['x-goog-api-key'], 'synthetic-test-key');
  const model = new URL(url).pathname.split('/').at(-1).split(':')[0];
  requestedModels.push(model);
  if (failedModels.has(model)) return Response.json({ error: { status: 'UNAVAILABLE' } }, { status: 503 });
  upstreamCalls.push(JSON.parse(options.body));
  return Response.json({ candidates: [{ content: { parts: [{ text: JSON.stringify(modelDraft) }] } }] });
};

await import('../../supabase/functions/uma-draft/index.ts');
const today = new Date().toISOString().slice(0, 10);
function invoke(body, token = 'synthetic-session') {
  const headers = token ? { Authorization: 'Bearer ' + token } : {};
  return handler(new Request('https://seruma.invalid', { method: 'POST', headers, body: JSON.stringify(body) }));
}

assert.equal((await invoke({ operation: 'tasks', text: 'Cuci baju', today, consent: true }, null)).status, 401);
for (const operation of ['leave', 'receipt', 'tasks', 'agreement']) {
  assert.equal((await invoke({ operation })).status, 400);
}
assert.equal(upstreamCalls.length, 0);

const taskRequest = { operation: 'tasks', text: 'Besok pagi cuci baju.', today, consent: true };
databaseStatus = 403;
assert.equal((await invoke(taskRequest)).status, 403);
databaseStatus = 200;
database = { limited: true };
assert.equal((await invoke(taskRequest)).status, 429);
assert.equal(upstreamCalls.length, 0);
database = {};

modelDraft = { tasks: [{ title: 'Cuci baju', date: '2026-02-31', slot: 'Malam', recurring: false }] };
assert.deepEqual(await (await invoke(taskRequest)).json(), {
  tasks: [{ title: 'Cuci baju', date: null, slot: null, recurring: false }],
});
modelDraft = { date: today, proposed_date: today, note: null, time: 'Pagi' };
const leave = { operation: 'leave', media: 'UklGRsynthetic', today, consent: true };
assert.equal((await invoke({ ...leave, text: 'Ketik lain' })).status, 400);
assert.deepEqual(await (await invoke(leave)).json(), { date: today, proposed_date: null, note: null, time: 'Pagi' });
assert.equal(upstreamCalls.at(-1).contents[0].parts[1].inlineData.mimeType, 'audio/wav');

modelDraft = { date: today, amounts: [1700000, 1700000, 1750000, -1, 1000000001] };
assert.deepEqual(await (await invoke({ operation: 'receipt', media: '/9j/synthetic', consent: true })).json(), {
  date: today, amounts: [1700000, 1750000],
});
assert.equal(upstreamCalls.at(-1).contents[0].parts[1].inlineData.mimeType, 'image/jpeg');

database = { before: { title: 'Kutipan pribadi lama', amount: 1500000 }, after: {
  title: 'Kutipan pribadi baru', amount: 1700000, terms: { hours: 8 }, note: 'Catatan pribadi',
} };
modelDraft = { highlights: ['amount', 'name', 'hours', 'amount'] };
const agreement = { operation: 'agreement', agreement: 'synthetic-entry', consent: true };
assert.deepEqual(await (await invoke(agreement)).json(), { highlights: ['amount', 'hours'] });
const context = upstreamCalls.at(-1).contents[0].parts[0].text;
assert.doesNotMatch(context, /Kutipan|Catatan|1700000|1500000/);

failedModels.add('gemini-3.5-flash-lite');
modelDraft = { tasks: [] };
assert.equal((await invoke(taskRequest)).status, 200);
assert.deepEqual(requestedModels.slice(-2), ['gemini-3.5-flash-lite', 'gemini-3.8-flash']);
env.delete('GEMINI_API_KEY');
assert.equal((await invoke(taskRequest)).status, 503);
assert.equal(upstreamCalls.length, 5);
console.log('Lulus: persetujuan, autentikasi, kuota, empat respons terstruktur, dan pembatasan payload.');
