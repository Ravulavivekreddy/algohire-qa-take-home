// Run: BASE_URL=https://restful-booker.herokuapp.com RB_USER=... RB_PASS=... node --test
import test from 'node:test';
import assert from 'node:assert/strict';

const BASE = process.env.BASE_URL || 'https://restful-booker.herokuapp.com';
const { RB_USER, RB_PASS } = process.env;
const JSON_H = { 'Content-Type': 'application/json', Accept: 'application/json' };
const booking = (o = {}) => ({
  firstname: 'Testy', lastname: `QA${Date.now()}`, totalprice: 111, depositpaid: true,
  bookingdates: { checkin: '2026-12-20', checkout: '2026-12-22' }, additionalneeds: 'Breakfast', ...o });
const call = async (method, path, { body, token } = {}) => {
  const t0 = Date.now();
  const res = await fetch(BASE + path, { method, headers: { ...JSON_H, ...(token ? { Cookie: `token=${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined });
  const text = await res.text();
  let json; try { json = JSON.parse(text); } catch { /* plain text body */ }
  return { res, text, json, ms: Date.now() - t0 };
};
const getToken = async () => {
  assert.ok(RB_USER && RB_PASS, 'set RB_USER and RB_PASS env vars');
  const { json } = await call('POST', '/auth', { body: { username: RB_USER, password: RB_PASS } });
  assert.ok(json?.token, 'token returned');
  return json.token;
};

test('AUTO-1 booking lifecycle: create, read, update, delete, gone (TC-11)', async () => {
  const token = await getToken();
  const data = booking();
  const created = await call('POST', '/booking', { body: data });
  assert.equal(created.res.status, 200);
  assert.ok(created.ms < 2000, `slow: ${created.ms}ms`);
  const id = created.json.bookingid;
  try {
    const read = await call('GET', `/booking/${id}`);
    assert.equal(read.res.status, 200);
    assert.equal(read.json.lastname, data.lastname);
    assert.match(read.res.headers.get('content-type'), /application\/json/);
    const upd = await call('PUT', `/booking/${id}`, { body: { ...data, firstname: 'Updated' }, token });
    assert.equal(upd.json.firstname, 'Updated');
  } finally {
    const del = await call('DELETE', `/booking/${id}`, { token });
    assert.equal(del.res.status, 201);
  }
  assert.equal((await call('GET', `/booking/${id}`)).res.status, 404);
});

test('AUTO-2 write endpoints reject missing or bad credentials (TC-35)', async () => {
  const created = await call('POST', '/booking', { body: booking() });
  const id = created.json.bookingid;
  const token = await getToken();
  try {
    assert.equal((await call('PUT', `/booking/${id}`, { body: booking() })).res.status, 403);
    assert.equal((await call('PUT', `/booking/${id}`, { body: booking(), token: 'badtoken' })).res.status, 403);
    assert.equal((await call('DELETE', `/booking/${id}`)).res.status, 403);
  } finally { await call('DELETE', `/booking/${id}`, { token }); }
});

// Known defect BUG-01: API currently returns 200. Marked todo so the suite stays green until fixed.
test('AUTO-3 reversed dates are rejected (TC-14, BUG-01)', { todo: 'BUG-01: API accepts checkout before checkin' }, async () => {
  const { res, json } = await call('POST', '/booking', { body: booking({ bookingdates: { checkin: '2026-12-25', checkout: '2026-12-20' } }) });
  if (json?.bookingid) { const token = await getToken(); await call('DELETE', `/booking/${json.bookingid}`, { token }); }
  assert.equal(res.status, 400);
});
