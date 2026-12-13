// Run with: node --test server/
import assert from 'node:assert/strict';
import { test } from 'node:test';
import worker from './worker.js';

const algorithm = {
  name: 'RSASSA-PKCS1-v1_5',
  modulusLength: 2048,
  publicExponent: new Uint8Array([1, 0, 1]),
  hash: 'SHA-256',
};
const pair = await crypto.subtle.generateKey(algorithm, true, ['sign', 'verify']);
const jwk = { ...(await crypto.subtle.exportKey('jwk', pair.publicKey)), kid: 'k1' };
const env = { FIREBASE_PROJECT_ID: 'demo', GEMINI_API_KEY: 'secret' };
const b64 = (data) => Buffer.from(data).toString('base64url');

async function token(changes = {}) {
  const now = Math.floor(Date.now() / 1000);
  const claims = {
    aud: 'demo',
    iss: 'https://securetoken.google.com/demo',
    sub: 'user-1',
    iat: now - 10,
    exp: now + 600,
    ...changes,
  };
  const signed = `${b64(JSON.stringify({ alg: 'RS256', kid: 'k1' }))}.${b64(JSON.stringify(claims))}`;
  const signature = await crypto.subtle.sign(algorithm.name, pair.privateKey, Buffer.from(signed));
  return `${signed}.${b64(signature)}`;
}

let forwarded;
globalThis.fetch = async (url, options) => {
  if (String(url).includes('/jwk/')) return Response.json({ keys: [jwk] });
  forwarded = { url: String(url), options };
  return Response.json({ ok: true });
};

const call = async (auth, model = 'gemini-2.5-flash', body = '{}') =>
  worker.fetch(
    new Request(`https://proxy.test/v1beta/models/${model}:generateContent`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${auth}` },
      body,
    }),
    env,
  );

test('a signed-in user is forwarded with the secret key', async () => {
  const res = await call(await token());
  assert.equal(res.status, 200);
  assert.equal(forwarded.options.headers['x-goog-api-key'], 'secret');
});

test('bad, expired, foreign or altered tokens are refused', async () => {
  const good = await token();
  const [head, , signature] = good.split('.');
  const altered = `${head}.${(await token({ sub: 'someone-else' })).split('.')[1]}.${signature}`;
  for (const auth of ['', 'nonsense', altered, await token({ exp: 1 }), await token({ aud: 'other' })]) {
    assert.equal((await call(auth)).status, 401);
  }
});

test('other models, huge bodies and floods are refused', async () => {
  const auth = await token({ sub: 'user-2' });
  assert.equal((await call(auth, 'gemini-pro-latest')).status, 404);
  assert.equal((await call(auth, 'gemini-2.5-flash', 'x'.repeat(40000))).status, 413);
  let last;
  for (let i = 0; i < 11; i++) last = await call(auth);
  assert.equal(last.status, 429);
});
