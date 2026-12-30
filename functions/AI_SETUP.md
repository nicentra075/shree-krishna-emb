# AI model photos: setup

The "Generate with AI" button in Add Design uses Cloudflare Workers AI.
It is free up to 10,000 Neurons a day (roughly 80 pictures). Stay on the
**Workers Free** plan: requests then stop at the limit instead of being charged.

## One-time setup
1. Create a free Cloudflare account: https://dash.cloudflare.com/sign-up/workers-and-pages
2. Open **Workers AI** > **Use REST API**.
3. Press **Create a Workers AI API Token**, create it, and copy the token.
4. Copy the **Account ID** from the same page.
5. In the project folder, run each command and paste the value when asked:
   ```bash
   firebase functions:secrets:set CLOUDFLARE_ACCOUNT_ID
   firebase functions:secrets:set CLOUDFLARE_AI_TOKEN
   ```
6. Deploy:
   ```bash
   firebase deploy --only functions:readDesignFile,functions:generateModelImage,functions:getDesignFilePreviews
   ```

Both secrets must exist before **any** full `firebase deploy --only functions`.

## Changing things later
- Better pictures: change `IMAGE_MODEL` in `src/ai/cloudflare.ts` to the 9B model
  (about 6 free pictures a day).
- Limits per person: `DAILY_LIMITS` in `src/ai/usage.ts`.
- Another provider: replace `src/ai/cloudflare.ts`.
- Wording: `src/ai/prompts.ts`.
