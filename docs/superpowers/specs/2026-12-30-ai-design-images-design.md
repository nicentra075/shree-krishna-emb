# AI model photos and EMB auto-fill (Add Design)

**Status:** approved in chat, 2026-12-30. Phase 1: photo and EMB. DST and DHE come later.

## Goal
Staff (admin or designer) can, from the Add/Edit Design form:
1. **From photo:** turn a plain design photo into a cover photo of a woman wearing the garment.
2. **From EMB file:** fill name, description, stitch count, colours, height and width, and
   make the same kind of cover photo.

Nothing enters the form until they press **Use This**. Nothing is saved until they save the design.

## Decisions
- **AI service: Cloudflare Workers AI.** 10,000 free Neurons a day. On the *Workers Free* plan,
  requests fail when that runs out; there is no charge. Google's image models have no free tier.
- **Image model `flux-2-klein-4b`:** about 125 Neurons a picture (roughly 80 a day). The 9B model
  looks better but costs about 1,545 (6 a day). One constant in `functions/src/ai/cloudflare.ts`.
- **Text model `gemma-4-26b-a4b-it`:** reads the picture, writes the name and description.
- **Facts are read from the file, never guessed by AI.** Stitches, colours and size come from the
  EMB information block. Sizes are in millimetres.
- **The EMB file itself never goes to the AI service.** Only the photo or the preview does.
- **Limits:** 20 pictures and 40 file reads per person per day (UTC, like the free allowance).

## Parts
- `functions/src/ai/embFile.ts` reads an EMB: facts plus the embedded preview.
- `functions/src/ai/cloudflare.ts` calls the AI service. Swap this file to change provider.
- `functions/src/ai/index.ts` callables `readDesignFile` and `generateModelImage`.
- Admin app: `AiDesignRepository` → `AiDesignCubit` → `AiGenerateDialog`.

## Known limits
- AI may change small embroidery details; the reviewer must compare before approving.
- The model accepts reference photos under 512px, so very fine detail is lost.
- Older EMB files only hold a 100px preview; those need a design photo for the picture.
