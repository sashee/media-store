// What the player says it plays from (SPEC §7.1): the queue's source (resume.js), in words. Plain functions of data.

import { ARTISTS } from "./artists.js";
import { FILES, UPLOADS } from "./packages.js";

const names = (path) => path.join(" / ");

/** What the folder `path` (from the root) is to the user, as { kind, name }; `kind` is null where the name says it all. */
function folderInWords(path) {
  const [root, name, ...below] = path;
  if (root === undefined) return { kind: null, name: "All music" };
  if (root === ARTISTS[0]) {
    if (name === undefined) return { kind: null, name: "All artists" };
    return below.length === 0 ? { kind: "Artist", name } : { kind: "Album", name: names(below) };
  }
  if (root === UPLOADS[0]) {
    if (name === undefined) return { kind: null, name: "All uploads" };
    // A package's tracks are all below its files/, which says nothing.
    return { kind: "Upload", name: names([name, ...(below[0] === FILES ? below.slice(1) : below)]) };
  }
  return { kind: "Folder", name: names(path) };
}

/** A queue's source in words: "Album · Debut", "Artist · Band", "♥ Liked · Band", "♥ Likes", "All music". */
export function sourceLabel(source) {
  if (source.kind === "likes") return "♥ Likes";
  const { kind, name } = folderInWords(source.path);
  const shown = source.kind === "likedBelow" ? "♥ Liked" : kind;
  return shown ? `${shown} · ${name}` : name;
}
