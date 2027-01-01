import { test } from "node:test";
import assert from "node:assert/strict";

import { sourceLabel } from "../../public/js/playing-from.js";

const folder = (...path) => sourceLabel({ kind: "folder", path });
const below = (...path) => sourceLabel({ kind: "below", path });
const likedBelow = (...path) => sourceLabel({ kind: "likedBelow", path });

test("an album and an artist are said by name, whether a track in it or Play all started it", () => {
  assert.equal(folder("artists", "Band", "Debut"), "Album · Debut");
  assert.equal(below("artists", "Band", "Debut"), "Album · Debut");
  assert.equal(below("artists", "Band"), "Artist · Band");
});

test("the liked ones of an artist or an album, and the likes", () => {
  assert.equal(likedBelow("artists", "Band"), "♥ Liked · Band");
  assert.equal(likedBelow("artists", "Band", "Debut"), "♥ Liked · Debut");
  assert.equal(sourceLabel({ kind: "likes" }), "♥ Likes");
});

test("a package is said by its name, with the folders in it but not its files/", () => {
  assert.equal(below("uploads", "Mixtape"), "Upload · Mixtape");
  assert.equal(folder("uploads", "Mixtape", "files"), "Upload · Mixtape");
  assert.equal(folder("uploads", "Mixtape", "files", "Box", "CD1"), "Upload · Mixtape / Box / CD1");
  assert.equal(folder("uploads", "Mixtape", "files", "files"), "Upload · Mixtape / files", "a folder of its own called that");
});

test("everything, all artists and all uploads; any other folder by its path", () => {
  assert.equal(below(), "All music");
  assert.equal(below("artists"), "All artists");
  assert.equal(below("uploads"), "All uploads");
  assert.equal(below("lists", "likes"), "Folder · lists / likes");
});
