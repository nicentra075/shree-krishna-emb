import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { afterEach, test } from "node:test";

import { aiError, askAboutImage, drawImage } from "../ai/cloudflare";
import { drawDst } from "../ai/dstFile";
import { EmbError, readEmb } from "../ai/embFile";
import { garmentText, modelImagePrompt, parseDesignText } from "../ai/prompts";
import { imagePathFromUrl } from "../ai/sources";
import { usageToday } from "../ai/usage";

const sample = (name: string) =>
  readFileSync(join(__dirname, "../../../../docs/designs_file_folder", name));

const realFetch = globalThis.fetch;
afterEach(() => {
  globalThis.fetch = realFetch;
});

test("reads exact facts and a clear preview from a newer EMB", () => {
  const { preview, ...facts } = readEmb(sample("5431-Top.EMB"));
  assert.deepEqual(facts, {
    title: "5431-Top",
    stitchCount: 145129,
    colorCount: 1,
    heightMm: 1097,
    widthMm: 612,
    threadColors: ["Dark Green"],
  });
  assert.ok(preview && "jpeg" in preview);
});

test("reads an older EMB that only has the small icon", () => {
  const info = readEmb(sample("5261-Top.EMB"));
  assert.equal(info.stitchCount, 189970);
  assert.equal(info.colorCount, 2);
  assert.equal(info.heightMm, 1053);
  assert.equal(info.widthMm, 609);
  assert.deepEqual(info.threadColors, []);
  assert.ok(info.preview && "raw" in info.preview);
  const { data, width, height } = info.preview.raw;
  assert.deepEqual([width, height, data.length], [100, 100, 30000]);
  // White corner, green stitches in the middle.
  assert.deepEqual([...data.subarray(0, 3)], [255, 255, 255]);
  const middle = (85 * 100 + 50) * 3;
  assert.deepEqual([...data.subarray(middle, middle + 3)], [0, 153, 0]);
});

test("other, cut short or looping files give a clear error", () => {
  const emb = sample("5431-Top.EMB");
  const looping = Buffer.from(emb);
  const fatSector = looping.readUInt32LE(76);
  const directory = looping.readUInt32LE(48);
  looping.writeUInt32LE(directory, (fatSector + 1) * 512 + directory * 4);
  for (const bytes of [
    Buffer.alloc(0),
    Buffer.from("not an embroidery file".repeat(50)),
    emb.subarray(0, 600),
    emb.subarray(0, 200_000),
    looping,
  ]) {
    assert.throws(() => readEmb(bytes), EmbError);
  }
});

test("only flat catalog images in our Storage can be read", () => {
  const link = (path: string) =>
    `https://firebasestorage.googleapis.com/v0/b/x/o/${encodeURIComponent(path)}?alt=media`;
  assert.equal(imagePathFromUrl(link("media/1_a.jpg")), "media/1_a.jpg");
  assert.equal(imagePathFromUrl(link("designs/1.png")), "designs/1.png");
  for (const bad of [
    link("designs/d1/original/a.jpg"),
    link("design_files/a.emb"),
    link("media/../design_files/a.emb"),
    "https://example.com/v0/b/x/o/media%2Fa.jpg",
    "http://169.254.169.254/",
    "",
    7,
  ]) {
    assert.equal(imagePathFromUrl(bad), null, String(bad));
  }
});

test("built-in garments get good wording, custom ones are passed on", () => {
  assert.match(garmentText("saree") ?? "", /silk saree/);
  assert.equal(garmentText(" Saree "), garmentText("saree"));
  assert.equal(
    garmentText("Anarkali,\n floor-length"),
    "this Indian garment: Anarkali, floor-length",
  );
  assert.match(garmentText("toString") ?? "", /: toString$/);
  assert.ok((garmentText("z".repeat(900)) ?? "").length < 230);
  for (const bad of [null, "", "  ", 7]) assert.equal(garmentText(bad), null);
});

test("notes are trimmed", () => {
  assert.match(modelImagePrompt("a kurti", "red  silk\n"), /request: red silk\./);
  assert.doesNotMatch(modelImagePrompt("a kurti", "  "), /Additional request/);
  assert.ok(!modelImagePrompt("a kurti", "z".repeat(900)).includes("z".repeat(201)));
});

test("the AI's name and description are found inside extra text", () => {
  const good = { name: "Floral Vine", description: "Vines. Buttis." };
  assert.deepEqual(
    parseDesignText("Sure!\n```json\n" + JSON.stringify(good) + "\n```"),
    good,
  );
  for (const bad of ["", "no json", '{"name":"x"}', '{"name":"","description":"y"}']) {
    assert.equal(parseDesignText(bad), null);
  }
});

test("daily counts start again on a new day", () => {
  const saved = { day: "2026-12-30", image: 20, text: 3 };
  assert.deepEqual(usageToday(saved, "2026-12-30"), saved);
  assert.deepEqual(usageToday(saved, "2026-12-31"), {
    day: "2026-12-31",
    image: 0,
    text: 0,
  });
  assert.equal(usageToday(undefined, "2026-12-31").image, 0);
});

test("AI service errors become messages staff can act on", () => {
  const used = aiError(
    429,
    "4006 you have used up your daily free allocation of 10,000 neurons",
  );
  assert.equal(used.code, "resource-exhausted");
  assert.equal(aiError(401, "Authentication error").code, "failed-precondition");
  assert.equal(aiError(400, "input was flagged").code, "invalid-argument");
  assert.equal(aiError(429, "rate limited").code, "unavailable");
  assert.equal(aiError(500, "").code, "unavailable");
});

const account = { accountId: "acc", token: " tok\n" };

test("drawImage sends the picture as a form and decodes the reply", async () => {
  let url = "";
  let init: RequestInit = {};
  globalThis.fetch = (async (u: string, i: RequestInit) => {
    url = u;
    init = i;
    return Response.json({
      success: true,
      result: { image: Buffer.from("pic").toString("base64") },
    });
  }) as typeof fetch;
  const out = await drawImage(account, "a saree", Buffer.from("ref"));
  assert.equal(out.toString(), "pic");
  assert.match(url, /accounts\/acc\/ai\/run\/@cf\/black-forest-labs\/flux-2/);
  const headers = init.headers as Record<string, string>;
  assert.equal(headers.Authorization, "Bearer tok");
  assert.equal(headers["Content-Type"], undefined);
  const form = init.body as FormData;
  assert.equal(form.get("prompt"), "a saree");
  assert.equal(await (form.get("input_image_0") as Blob).text(), "ref");
});

test("askAboutImage returns the reply; a failed call throws", async () => {
  globalThis.fetch = (async () =>
    Response.json({
      success: true,
      result: { choices: [{ message: { content: "hello" } }] },
    })) as typeof fetch;
  assert.equal(await askAboutImage(account, "?", Buffer.from("x")), "hello");

  globalThis.fetch = (async () =>
    Response.json(
      { success: false, errors: [{ code: 10000, message: "Auth" }] },
      { status: 401 },
    )) as typeof fetch;
  await assert.rejects(
    askAboutImage(account, "?", Buffer.from("x")),
    /rejected our key/,
  );
  globalThis.fetch = (async () => {
    throw new Error("offline");
  }) as typeof fetch;
  await assert.rejects(askAboutImage(account, "?", Buffer.from("x")), /busy/);
});

/** A DST with the given raw stitch records after a normal header. */
const dst = (...records: number[][]) =>
  Buffer.concat([
    Buffer.from("LA:test\r".padEnd(512, " ")),
    Buffer.from([...records, [0, 0, 0xf3]].flat()),
  ]);

test("DST stitches are drawn the right way up, jumps are not", () => {
  const right81 = [0, 0, 0b00000111];
  const up81 = [0, 0, 0b00100011];
  const jumpLeft81 = [0, 0, 0b10001011];
  const newThread = [0, 0, 0xc3];
  const picture = drawDst(dst(right81, up81, newThread, jumpLeft81, up81));
  assert.ok(picture);
  // 81 wide by 162 high, drawn 960 px high inside a 20 px margin.
  assert.deepEqual([picture.width, picture.height], [520, 1000]);
  const at = (x: number, y: number) => [
    ...picture.data.subarray((y * 520 + x) * 3, (y * 520 + x) * 3 + 3),
  ];
  const white = [255, 255, 255];
  assert.deepEqual(at(250, 980), [31, 78, 160]); // bottom, first thread
  assert.deepEqual(at(500, 700), [31, 78, 160]); // up the right side
  assert.deepEqual(at(20, 200), [176, 38, 50]); // second thread, top left
  assert.deepEqual(at(250, 500), white); // the jump across leaves no line
  assert.deepEqual(at(20, 800), white);
});

test("files that are not a DST give no picture", () => {
  assert.equal(drawDst(Buffer.alloc(0)), null);
  assert.equal(drawDst(Buffer.from("PK zip file".padEnd(900, "x"))), null);
  assert.equal(drawDst(dst()), null);
});
