// Pictures and clips are not in git. They are files in a GitHub Release, listed in media.json with their size and
// checksum, and kept locally in Help/.media.
//
//   bun run media add <files or folders>   copy new files into .media and list them in media.json
//                                          (a file that would change a listed name's contents is refused)
//   bun run media pull                     download what media.json lists and .media lacks
//   bun run media check                    compare .media with media.json, and list files no topic uses
//   bun run media push [--yes]             upload what the release lacks (without --yes it only says what it would do)

import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { HELP_DIR, languages, loadContent, usedMedia } from './content.ts';
import type { MediaFile, MediaManifest } from './types.ts';

export const MEDIA_DIR = join(HELP_DIR, '.media');
const MANIFEST = join(HELP_DIR, 'media.json');
const KINDS = /\.(jpg|png|mp4)$/;

const sha256 = (bytes: Uint8Array) => createHash('sha256').update(bytes).digest('hex');

/** The pixel size of a PNG or JPEG, read from its header. A clip takes the size of its still picture. */
export function imageSize(bytes: Uint8Array): { w: number; h: number } | undefined {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (bytes[0] === 0x89 && bytes[1] === 0x50) return { w: view.getUint32(16), h: view.getUint32(20) };
  if (bytes[0] !== 0xff || bytes[1] !== 0xd8) return undefined;
  let at = 2;
  while (at + 9 < bytes.length) {
    if (bytes[at] !== 0xff) return undefined;
    const marker = bytes[at + 1]!;
    // The frame headers that carry the size: SOF0 to SOF15, except the 3 markers in that range that are not frames.
    if (marker >= 0xc0 && marker <= 0xcf && marker !== 0xc4 && marker !== 0xc8 && marker !== 0xcc) return { w: view.getUint16(at + 7), h: view.getUint16(at + 5) };
    at += 2 + view.getUint16(at + 2);
  }
  return undefined;
}

const readManifest = () => JSON.parse(readFileSync(MANIFEST, 'utf8')) as MediaManifest;

function writeManifest(manifest: MediaManifest) {
  const files = Object.fromEntries(Object.entries(manifest.files).sort(([a], [b]) => a.localeCompare(b)));
  const lines = Object.entries(files).map(([name, file]) => `    ${JSON.stringify(name)}: ${JSON.stringify(file)}`);
  writeFileSync(MANIFEST, `{\n  "repo": ${JSON.stringify(manifest.repo)},\n  "release": ${JSON.stringify(manifest.release)},\n  "files": {\n${lines.join(',\n')}\n  }\n}\n`);
}

function describe(path: string): MediaFile {
  const bytes = readFileSync(path);
  const size = path.endsWith('.mp4') ? { w: 0, h: 0 } : imageSize(bytes);
  if (!size) throw new Error(`${path} is not a PNG or JPEG picture.`);
  return { ...size, bytes: bytes.length, sha256: sha256(bytes) };
}

/**
 * The names that media.json already lists with other contents. A picture or a clip is never changed in place: a
 * browser keeps it for a year (see headers.ts), so a reader who has the old one would go on seeing it. The changed
 * file gets a new name instead.
 */
export function changedInPlace(manifest: MediaManifest, files: { name: string; sha256: string }[]): string[] {
  return files.filter(file => manifest.files[file.name] && manifest.files[file.name]!.sha256 !== file.sha256).map(file => file.name);
}

/** What `media add` says when it refuses files that would change a listed name's contents. */
export const inPlaceMessage = (names: string[]) =>
  `${names.length === 1 ? 'This name is' : 'These names are'} already in media.json with other contents: ${names.join(', ')}.\n` +
  'A picture or a clip is never changed in place, because browsers keep it for a year. Give the new file a new name, such as sign-in-1-v2.jpg, ' +
  'point the topics at the new name, and take the old name out of media.json. Nothing was added.';

function add(paths: string[]) {
  const manifest = readManifest();
  mkdirSync(MEDIA_DIR, { recursive: true });
  const files = paths.flatMap(path => (statSync(path).isDirectory() ? readdirSync(path).map(name => join(path, name)) : [path])).filter(path => KINDS.test(path));
  const described = files.map(path => ({ path, name: basename(path), file: describe(path) }));
  const refused = changedInPlace(manifest, described.map(({ name, file }) => ({ name, sha256: file.sha256 })));
  if (refused.length) {
    console.error(inPlaceMessage(refused));
    process.exit(1);
  }
  let changed = 0;
  for (const { path, name, file } of described) {
    if (manifest.files[name]?.sha256 === file.sha256 && existsSync(join(MEDIA_DIR, name))) continue;
    copyFileSync(path, join(MEDIA_DIR, name));
    manifest.files[name] = file;
    changed++;
  }
  // A clip is laid out with the size of its still picture.
  for (const [name, file] of Object.entries(manifest.files)) {
    const still = manifest.files[name.replace(/\.mp4$/, '-still.jpg')];
    if (name.endsWith('.mp4') && still) Object.assign(file, { w: still.w, h: still.h });
  }
  writeManifest(manifest);
  console.log(`${changed} of ${files.length} files were added. media.json now lists ${Object.keys(manifest.files).length}.`);
}

const assetUrl = (manifest: MediaManifest, name: string) => `https://github.com/${manifest.repo}/releases/download/${manifest.release}/${name}`;

/** The files media.json lists that .media lacks, or holds with other contents. */
export function missingMedia(manifest: MediaManifest, names: Iterable<string> = Object.keys(manifest.files)): string[] {
  return [...names].filter(name => {
    const path = join(MEDIA_DIR, name);
    return !existsSync(path) || statSync(path).size !== manifest.files[name]?.bytes;
  });
}

async function pull() {
  const manifest = readManifest();
  const missing = missingMedia(manifest);
  mkdirSync(MEDIA_DIR, { recursive: true });
  let failed = 0;
  for (const name of missing) {
    const response = await fetch(assetUrl(manifest, name));
    const bytes = response.ok ? new Uint8Array(await response.arrayBuffer()) : undefined;
    if (!bytes || sha256(bytes) !== manifest.files[name]!.sha256) {
      console.error(`${name}: ${bytes ? 'the download does not match media.json' : `HTTP ${response.status}`}`);
      failed++;
      continue;
    }
    writeFileSync(join(MEDIA_DIR, name), bytes);
  }
  console.log(`${missing.length - failed} files downloaded from ${manifest.repo} release ${manifest.release}; ${failed} failed; ${Object.keys(manifest.files).length - missing.length} were already here.`);
  if (failed) process.exit(1);
}

function check() {
  const content = loadContent();
  const manifest = content.media;
  // A picture is used when a page shows it in any language: an Arabic page shows ar-<name> where one exists.
  const used = new Set(languages().flatMap(code => [...usedMedia(loadContent(HELP_DIR, code))]));
  const missing = missingMedia(manifest);
  const wrong = Object.keys(manifest.files).filter(name => !missing.includes(name) && sha256(readFileSync(join(MEDIA_DIR, name))) !== manifest.files[name]!.sha256);
  const unused = Object.keys(manifest.files).filter(name => !used.has(name));
  const bytes = [...used].reduce((sum, name) => sum + (manifest.files[name]?.bytes ?? 0), 0);
  console.log(`${used.size} files are used (${(bytes / 1e6).toFixed(1)} MB). media.json lists ${Object.keys(manifest.files).length}.`);
  if (missing.length) console.log(`Not in .media (run: bun run media pull):\n  ${missing.join('\n  ')}`);
  if (wrong.length) console.log(`Different from media.json. A picture is never changed in place: give the changed file a new name, or pull the listed one again.\n  ${wrong.join('\n  ')}`);
  if (unused.length) console.log(`Listed but used by no topic:\n  ${unused.join('\n  ')}`);
  if (missing.length || wrong.length) process.exit(1);
}

function gh(args: string[]) {
  const result = spawnSync('gh', args, { encoding: 'utf8' });
  return { ok: result.status === 0, out: result.stdout ?? '', err: result.stderr ?? '' };
}

function push(yes: boolean) {
  const manifest = readManifest();
  const view = gh(['release', 'view', manifest.release, '--repo', manifest.repo, '--json', 'assets']);
  const have = new Map<string, number>(view.ok ? (JSON.parse(view.out).assets as { name: string; size: number }[]).map(asset => [asset.name, asset.size]) : []);
  const local = missingMedia(manifest);
  if (local.length) throw new Error(`${local.length} files are listed in media.json but are not in .media, such as ${local[0]}.`);
  const upload = Object.entries(manifest.files).filter(([name, file]) => have.get(name) !== file.bytes).map(([name]) => name);
  const megabytes = (upload.reduce((sum, name) => sum + manifest.files[name]!.bytes, 0) / 1e6).toFixed(1);
  console.log(`${manifest.repo} release ${manifest.release}: ${view.ok ? `exists with ${have.size} files` : 'does not exist yet'}. ${upload.length} files to upload (${megabytes} MB).`);
  if (!yes) return console.log('Nothing was changed. Run again with --yes to create the release and upload.');
  if (!view.ok) {
    const notes = 'Pictures and clips for the help center in Help/. The build downloads them; see Help/README.md. This is not an app release.';
    const made = gh(['release', 'create', manifest.release, '--repo', manifest.repo, '--title', `Help center media (${manifest.release})`, '--notes', notes, '--latest=false']);
    if (!made.ok) throw new Error(made.err);
  }
  for (let at = 0; at < upload.length; at += 20) {
    const done = gh(['release', 'upload', manifest.release, '--repo', manifest.repo, '--clobber', ...upload.slice(at, at + 20).map(name => join(MEDIA_DIR, name))]);
    if (!done.ok) throw new Error(done.err);
    console.log(`uploaded ${Math.min(at + 20, upload.length)} of ${upload.length}`);
  }
}

if (import.meta.main) {
  const [command, ...rest] = process.argv.slice(2);
  if (command === 'add' && rest.length) add(rest);
  else if (command === 'pull') await pull();
  else if (command === 'check') check();
  else if (command === 'push') push(rest.includes('--yes'));
  else console.log('Usage: bun run media add <files or folders> | pull | check | push [--yes]');
}
