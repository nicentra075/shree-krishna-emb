/** Design file protection, run against the Firestore EMULATOR. */
import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";

const enabled = !!process.env.FIRESTORE_EMULATOR_HOST;
process.env.GCLOUD_PROJECT ||= "demo-payments";

import {
  createDownloadLinks,
  LINK_TTL_MS,
  pathFromUrl,
  protectDesignFiles,
  resolveLink,
} from "../downloads/designFiles";
import { db } from "../lib/firebase";

const END = "https://x/downloadDesignFile";
const url = (name: string) =>
  `https://firebasestorage.googleapis.com/v0/b/b/o/design_files%2F${name}?alt=media&token=t`;

test("only design_files links from Firebase Storage become paths", () => {
  assert.equal(pathFromUrl(url("a%20b.dst")), "design_files/a b.dst");
  assert.equal(pathFromUrl(url("").replace("design_files", "users")), null);
  assert.equal(pathFromUrl("https://evil.com/o/design_files%2Fa"), null);
  assert.equal(pathFromUrl(undefined), null);
});

const design = db.collection("designs").doc("dl1");
beforeEach(async () => {
  if (!enabled) return;
  await db.recursiveDelete(db.collection("download_links"));
  await db.recursiveDelete(db.collection("designs"));
  await db.doc("users/buyer/purchases/dl1").set({ designId: "dl1" });
  await design.set({
    name: "Rose",
    designFiles: [
      { format: "DST", name: "a.dst", url: url("1_a.dst"), sizeBytes: 5 },
      { format: "EMB", name: "b.emb", path: "design_files/2_b.emb" },
      { format: "DHE", name: "x", path: "users/secret.jpg" },
      { format: "DHE", name: "ext.dhe", url: "https://other.com/ext.dhe" },
    ],
  });
});

const tokenOf = (link: string) => {
  const q = new URL(link).searchParams;
  return [q.get("t"), q.get("i")] as const;
};

test("buyer gets working links; others get none", { skip: !enabled }, async () => {
  assert.equal(await createDownloadLinks(db, "stranger", "dl1", END), null);
  const links = await createDownloadLinks(db, "buyer", "dl1", END);
  assert.deepEqual(links!.map((l) => l.index), [0, 1, 3]);
  assert.equal(await resolveLink(db, ...tokenOf(links![0].url)), "design_files/1_a.dst");
  assert.equal(await resolveLink(db, ...tokenOf(links![1].url)), "design_files/2_b.emb");
  assert.equal(links![2].url, "https://other.com/ext.dhe");
});

test("links expire, can't be guessed or extended", { skip: !enabled }, async () => {
  const links = await createDownloadLinks(db, "buyer", "dl1", END, 1000);
  const [t, i] = tokenOf(links![0].url);
  assert.ok(await resolveLink(db, t, i, 1000 + LINK_TTL_MS));
  assert.equal(await resolveLink(db, t, i, 1001 + LINK_TTL_MS), null);
  assert.equal(await resolveLink(db, t, "9", 1000), null);
  assert.equal(await resolveLink(db, "f".repeat(64), "0", 1000), null);
  assert.equal(await resolveLink(db, ["a"], "0", 1000), null);
  // Expired links are cleaned up by the next request.
  await createDownloadLinks(db, "buyer", "dl1", END, 1001 + LINK_TTL_MS);
  assert.equal((await db.collection("download_links").get()).size, 1);
});

test("protecting removes links, keeps files, can rerun", { skip: !enabled }, async () => {
  const revoked: string[] = [];
  const stored = ["design_files/1_a.dst", "design_files/2_b.emb"].map((name) => ({
    name,
    metadata: { metadata: { firebaseStorageDownloadTokens: "t" } } as {
      metadata?: Record<string, unknown>;
    },
    async setMetadata(m: { metadata: Record<string, string | null> }) {
      assert.deepEqual(m.metadata, { firebaseStorageDownloadTokens: null });
      this.metadata = {};
      revoked.push(name);
    },
  }));
  const bucket = { getFiles: async () => [stored] as [typeof stored] };
  assert.deepEqual(await protectDesignFiles(db, bucket), { designs: 1, files: 2 });
  assert.equal(revoked.length, 2);
  const after = (await design.get()).data()!;
  assert.equal(after.name, "Rose");
  assert.deepEqual(after.designFiles[0], {
    format: "DST",
    name: "a.dst",
    path: "design_files/1_a.dst",
    sizeBytes: 5,
  });
  assert.equal(after.designFiles[3].url, "https://other.com/ext.dhe");
  assert.equal((await createDownloadLinks(db, "buyer", "dl1", END))!.length, 3);
  assert.deepEqual(await protectDesignFiles(db, bucket), { designs: 0, files: 0 });
});
