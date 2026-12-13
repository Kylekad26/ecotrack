// Keeps the Gemini key off the phone. The app sends its Firebase sign-in token;
// this Worker checks it and forwards the request to Gemini with the secret key.

const MODELS = ['gemini-2.5-flash', 'gemini-flash-latest', 'gemini-2.5-flash-lite'];
const KEYS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const MAX_BYTES = 32 * 1024;
const PER_MINUTE = 10;

// Best effort only: each Worker instance counts for itself.
const recent = new Map();

let cachedKeys = { until: 0, keys: [] };

async function signingKeys() {
  if (Date.now() > cachedKeys.until) {
    const res = await fetch(KEYS_URL);
    if (!res.ok) throw new Error('no signing keys');
    cachedKeys = { until: Date.now() + 3600e3, keys: (await res.json()).keys };
  }
  return cachedKeys.keys;
}

const decode = (part) =>
  Uint8Array.from(atob(part.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
const json = (part) => JSON.parse(new TextDecoder().decode(decode(part)));

/** The user id in a valid Firebase ID token for this project, otherwise null. */
export async function userOf(token, projectId) {
  try {
    const [head, body, signature] = token.split('.');
    const header = json(head);
    const claims = json(body);
    const now = Date.now() / 1000;
    if (
      header.alg !== 'RS256' ||
      claims.aud !== projectId ||
      claims.iss !== `https://securetoken.google.com/${projectId}` ||
      !(claims.exp > now) ||
      !(claims.iat <= now + 60) ||
      !claims.sub
    ) {
      return null;
    }
    const jwk = (await signingKeys()).find((k) => k.kid === header.kid);
    if (!jwk) return null;
    const algorithm = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
    const key = await crypto.subtle.importKey('jwk', jwk, algorithm, false, ['verify']);
    const signed = new TextEncoder().encode(`${head}.${body}`);
    return (await crypto.subtle.verify(algorithm, key, decode(signature), signed))
      ? claims.sub
      : null;
  } catch {
    return null;
  }
}

function tooMany(user) {
  const now = Date.now();
  const calls = (recent.get(user) ?? []).filter((t) => now - t < 60e3);
  calls.push(now);
  recent.set(user, calls);
  return calls.length > PER_MINUTE;
}

const fail = (status, message) => Response.json({ error: { message } }, { status });

export default {
  async fetch(request, env) {
    const match = new URL(request.url).pathname.match(/^\/v1beta\/models\/([\w.-]+):generateContent$/);
    if (request.method !== 'POST' || !match || !MODELS.includes(match[1])) {
      return fail(404, 'Not found');
    }
    const token = (request.headers.get('Authorization') ?? '').replace(/^Bearer /, '');
    const user = await userOf(token, env.FIREBASE_PROJECT_ID);
    if (!user) return fail(401, 'Sign in first');
    if (tooMany(user)) return fail(429, 'Too many requests. Wait a minute.');

    const body = await request.arrayBuffer();
    if (body.byteLength > MAX_BYTES) return fail(413, 'Request too large');

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${match[1]}:generateContent`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-goog-api-key': env.GEMINI_API_KEY },
        body,
      },
    );
    return new Response(res.body, {
      status: res.status,
      headers: { 'Content-Type': 'application/json' },
    });
  },
};
