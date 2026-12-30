/** Run with: npm run test:ai (needs the Firestore emulator). */
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { beforeEach, test } from "node:test";

const skip = !process.env.FIRESTORE_EMULATOR_HOST;
process.env.FIREBASE_CONFIG ??= JSON.stringify({
  projectId: "demo-payments",
  storageBucket: "demo-payments.appspot.com",
});
process.env.CLOUDFLARE_ACCOUNT_ID = "acc";
process.env.CLOUDFLARE_AI_TOKEN = "tok";

import { getStorage } from "firebase-admin/storage";
import sharp from "sharp";

import { generateModelImage, readDesignFile } from "../ai";
import { getDesignFilePreviews } from "../ai/filePreviews";
import { DAILY_LIMITS } from "../ai/usage";
import { db } from "../lib/firebase";

const emb = (name: string) =>
  readFileSync(join(__dirname, "../../../../docs/designs_file_folder", name));
const files: Record<string, Buffer> = {};
let aiCalls: string[] = [];
let downloads = 0;
let aiFails = false;

const call = (
  fn: unknown,
  uid: string | null,
  data: Record<string, unknown>,
  role?: string,
) =>
  (fn as { run(r: unknown): Promise<Record<string, unknown>> }).run({
    auth: uid ? { uid, token: role ? { role } : {} } : undefined,
    data,
  });
const usage = async (uid: string) =>
  (await db.collection("ai_usage").doc(uid).get()).data();
const photoUrl =
  "https://firebasestorage.googleapis.com/v0/b/b/o/media%2Fa.png?alt=media";

beforeEach(async () => {
  if (skip) return;
  aiCalls = [];
  aiFails = false;
  const picture = await sharp({
    create: { width: 900, height: 1200, channels: 3, background: "#0a0" },
  })
    .png()
    .toBuffer();
  files["media/a.png"] = picture;
  files["design_files/new.EMB"] = emb("5431-Top.EMB");
  files["design_files/old.EMB"] = emb("5261-Top.EMB");
  getStorage().bucket = (() => ({
    file: (path: string) => ({
      exists: async () => [path in files],
      getMetadata: async () => [{ size: files[path].length }],
      download: async () => {
        downloads++;
        return [files[path]];
      },
    }),
  })) as never;

  const realFetch = globalThis.fetch;
  globalThis.fetch = (async (url: string, init: RequestInit) => {
    if (!String(url).includes("api.cloudflare.com")) return realFetch(url, init);
    if (aiFails) return Response.json({ success: false }, { status: 500 });
    if (init.body instanceof FormData) {
      const sent = init.body.get("input_image_0") as Blob;
      const { width = 0, height = 0 } = await sharp(
        Buffer.from(await sent.arrayBuffer()),
      ).metadata();
      assert.ok(width < 512 && height < 512, `${width}x${height}`);
      aiCalls.push("draw");
      return Response.json({
        success: true,
        result: { image: picture.toString("base64") },
      });
    }
    aiCalls.push("text");
    const content = '{"name":"Vine Kurti","description":"Vines."}';
    return Response.json({
      success: true,
      result: { choices: [{ message: { content } }] },
    });
  }) as typeof fetch;

  for (const uid of ["d1", "u1", "full"]) {
    await db.collection("ai_usage").doc(uid).delete();
  }
  await db.collection("users").doc("d1").set({ role: "designer" });
  await db.collection("users").doc("u1").set({ role: "user" });
});

test("only admins and designers may use the AI", { skip }, async () => {
  const data = { garment: "saree", photoUrl };
  await assert.rejects(call(generateModelImage, null, data), /signed out/);
  await assert.rejects(call(generateModelImage, "u1", data), /Only admins/);
  await assert.rejects(
    call(readDesignFile, "u1", { filePath: "design_files/new.EMB" }, "user"),
    /Only admins/,
  );
  assert.deepEqual(aiCalls, []);
  await call(generateModelImage, "d1", data); // role from Firestore
  await call(generateModelImage, "a1", data, "admin"); // role from the claim
  assert.deepEqual(aiCalls, ["draw", "draw"]);
});

test("photo becomes a JPEG and is counted once", { skip }, async () => {
  const { imageBase64 } = await call(generateModelImage, "d1", {
    garment: "kurti",
    photoUrl,
  });
  const meta = await sharp(Buffer.from(String(imageBase64), "base64")).metadata();
  assert.equal(meta.format, "jpeg");
  assert.equal((await usage("d1"))?.image, 1);
});

test("a failed picture is not counted; the limit stops more", { skip }, async () => {
  aiFails = true;
  const data = { garment: "saree", photoUrl };
  await assert.rejects(call(generateModelImage, "d1", data), /busy/);
  assert.equal((await usage("d1"))?.image, 0);

  aiFails = false;
  const day = new Date().toISOString().slice(0, 10);
  await db
    .collection("ai_usage")
    .doc("d1")
    .set({ day, image: DAILY_LIMITS.image, text: 0 });
  await assert.rejects(call(generateModelImage, "d1", data), /today's limit/);
  assert.deepEqual(aiCalls, []);
});

test("EMB: facts, preview and text; picture from the preview", { skip }, async () => {
  const filePath = "design_files/new.EMB";
  const read = await call(readDesignFile, "d1", { filePath });
  assert.equal(read.stitchCount, 145129);
  assert.equal(read.suggestedName, "Vine Kurti");
  assert.equal(read.previewIsClear, true);
  assert.equal(read.aiNote, null);
  await call(generateModelImage, "d1", { garment: "kurti", filePath });
  assert.deepEqual(aiCalls, ["text", "draw"]);
});

test("EMB: an AI problem or old preview still gives the facts", { skip }, async () => {
  aiFails = true;
  const filePath = "design_files/old.EMB";
  const read = await call(readDesignFile, "d1", { filePath });
  assert.equal(read.stitchCount, 189970);
  assert.equal(read.suggestedName, null);
  assert.match(String(read.aiNote), /busy/);
  assert.equal(read.previewIsClear, false);
  await assert.rejects(
    call(generateModelImage, "d1", { garment: "kurti", filePath }),
    /too small/,
  );
});

test("other files and links are refused", { skip }, async () => {
  for (const [data, message] of [
    [{ filePath: "designs/a.emb" }, /Choose an EMB/],
    [{ filePath: "design_files/a.dst" }, /Only EMB/],
    [{ filePath: "design_files/gone.emb" }, /no longer/],
  ] as const) {
    await assert.rejects(call(readDesignFile, "d1", data), message);
  }
  await assert.rejects(
    call(generateModelImage, "d1", {
      garment: "saree",
      photoUrl: "https://example.com/a.jpg",
    }),
    /Upload the photo first/,
  );
});

test("library pictures: staff only, no AI, each file read once", { skip }, async () => {
  await db.recursiveDelete(db.collection("design_file_previews"));
  files["design_files/a.DST"] = Buffer.concat([
    Buffer.from("LA:a".padEnd(512, " ")),
    Buffer.from([0, 0, 0x07, 0, 0, 0x23, 0, 0, 0xf3]),
  ]);
  files["design_files/broken.emb"] = Buffer.from("nope");
  const paths = [
    "design_files/new.EMB",
    "design_files/old.EMB",
    "design_files/a.DST",
    "design_files/broken.emb",
    "design_files/x.dhe",
    "design_files/gone.emb",
  ];
  await assert.rejects(call(getDesignFilePreviews, "u1", { paths }), /Only admins/);
  await assert.rejects(
    call(getDesignFilePreviews, "d1", { paths: ["users/a.emb"] }),
    /design files/,
  );

  downloads = 0;
  const read = async () =>
    (await call(getDesignFilePreviews, "d1", { paths })).previews as Record<
      string,
      string | null
    >;
  const first = await read();
  for (const path of paths.slice(0, 3)) {
    const meta = await sharp(Buffer.from(first[path] ?? "", "base64")).metadata();
    assert.equal(meta.format, "jpeg", path);
  }
  assert.deepEqual(paths.slice(3).map((p) => first[p]), [null, null, null]);
  assert.equal(downloads, 4);
  assert.deepEqual(await read(), first);
  assert.equal(downloads, 4); // all from the cache
  assert.deepEqual(aiCalls, []);
});
