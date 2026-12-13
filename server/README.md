# Gemini key in the cloud

A key built into an APK can be extracted. This Cloudflare Worker holds it instead: the app
sends the user's Firebase sign-in token, the Worker checks it and calls Gemini.

Cloudflare has a free plan for Workers. From this folder:

1. Set `FIREBASE_PROJECT_ID` in `wrangler.toml`.
2. Sign in (opens a browser; create a free account if you have none):
   ```bash
   npx wrangler login
   ```
3. Store the key as a secret. Paste it when asked; it is not saved in the repo.
   ```bash
   npx wrangler secret put GEMINI_API_KEY
   ```
4. Deploy, and note the `https://….workers.dev` address it prints:
   ```bash
   npx wrangler deploy
   ```
5. In `env.json`, set `GEMINI_PROXY_URL` to that address and remove `GEMINI_API_KEY`. Build the
   app with `--dart-define-from-file=env.json`.

Limits: anyone who can sign up in your app can use it. The per-user rate limit is counted
separately by each Worker instance, so treat it as a brake, not a guarantee. Set a quota on the
key in Google AI Studio too.

Test the Worker without deploying:

```bash
node --test
```
