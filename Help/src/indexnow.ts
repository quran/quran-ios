// Tells search engines which pages changed, so they read them again within minutes and not days. It uses IndexNow
// (https://www.indexnow.org): one request with a list of addresses, which Bing, Yandex, Naver, Seznam and others
// share. Google does not take part; it reads sitemap.xml.
//
//   bun run indexnow note      before a deploy: note what is live now
//   bun run indexnow           say what would be sent. Sends nothing.
//   bun run indexnow --send    after a deploy: send the addresses that changed
//
// What changed is the difference between two sitemaps: the one that was live before the deploy, and the one just
// built. A page counts when its date differs, when it is new, or when it is gone. IndexNow asks for changed pages
// only, so a deploy that changed no topic sends nothing. When the live site was hidden from search engines, or had
// no sitemap, every page is sent: that deploy is the one that lets search engines in.
//
// The key in content/site.json is not a secret. IndexNow reads it from a file at the top of the hostname, which the
// build writes, to check that the list comes from the site itself.
//
// Nothing is sent for a site that search engines are kept out of. That is checked three times: the command is not
// run with HELP_URL, the built folder is an open build (it has the key file and its pages do not say noindex), and
// the live site serves the key file. Nothing is sent either when the live site could not be read before the
// deploy, because what changed is then not known. And nothing here can fail a deploy: whatever happens is said in
// words, and the command still ends well.

import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { HELP_DIR, loadContent } from './content.ts';
import type { Site } from './types.ts';

/** Any IndexNow address passes the list on to every search engine that takes part. */
export const ENDPOINT = 'https://api.indexnow.org/indexnow';

/** The name of the key file at the top of the hostname. */
export const keyFile = (site: Site) => `${site.indexNowKey}.txt`;

/**
 * What was live before a deploy. "open": search engines could read it, and this was its sitemap. "none": it was
 * hidden from them, or had no sitemap, so they know no page yet. "unknown": it could not be read.
 */
export type Noted = { live: 'open'; sitemap: string } | { live: 'none' } | { live: 'unknown'; why: string };

/** Where the command reads and writes. Tests name folders and a server of their own. */
export interface Places {
  /** The built site. */
  dist: string;
  /** The file `note` writes and `--send` reads, then removes. Not in git. */
  noted: string;
  endpoint: string;
  get: typeof fetch;
}

export const PLACES: Places = { dist: join(HELP_DIR, 'dist'), noted: join(HELP_DIR, '.indexnow/live.json'), endpoint: ENDPOINT, get: fetch };

/** The pages a sitemap lists, each with its date, or "" where it has none. */
export function sitemapPages(xml: string): Map<string, string> {
  const pages = new Map<string, string>();
  for (const [, url, date] of xml.matchAll(/<url>\s*<loc>([^<]*)<\/loc>(?:\s*<lastmod>([^<]*)<\/lastmod>)?\s*<\/url>/g)) pages.set(url!.replace(/&amp;/g, '&'), date ?? '');
  return pages;
}

/**
 * The addresses to send: pages of the built sitemap that are new or have another date than in the live one, and
 * pages of the live one that are gone, so that search engines drop them. Without a live sitemap, every page.
 */
export function changedPages(live: string | undefined, built: string): string[] {
  const now = sitemapPages(built);
  if (live === undefined) return [...now.keys()];
  const before = sitemapPages(live);
  return [...[...now].filter(([url, date]) => before.get(url) !== date).map(([url]) => url), ...[...before.keys()].filter(url => !now.has(url))];
}

/** The request IndexNow expects: the hostname, the key, where the key file is, and the addresses. */
export function indexNowRequest(site: Site, urls: string[]) {
  const { origin, hostname } = new URL(site.url);
  return { host: hostname, key: site.indexNowKey!, keyLocation: `${origin}/${keyFile(site)}`, urlList: urls };
}

/** Sends the request. Returns what happened in words, and never throws: a deploy does not depend on this. */
export async function send(body: ReturnType<typeof indexNowRequest>, endpoint = ENDPOINT): Promise<{ ok: boolean; message: string }> {
  try {
    const response = await fetch(endpoint, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=utf-8' }, body: JSON.stringify(body), signal: AbortSignal.timeout(20_000) });
    // 200: taken. 202: taken, and the key file is still to be checked, which is usual for a first request.
    if (response.status === 200 || response.status === 202) return { ok: true, message: `IndexNow took ${body.urlList.length} addresses (HTTP ${response.status}).` };
    const why: Record<number, string> = { 400: 'the request is not in the right form', 403: 'the key file was not found at the top of the hostname, or does not hold the key', 422: 'an address is not on this hostname, or the key is not in the right form', 429: 'too many requests' };
    return { ok: false, message: `IndexNow did not take the addresses: HTTP ${response.status}${why[response.status] ? `, ${why[response.status]}` : ''}.` };
  } catch (error) {
    return { ok: false, message: `IndexNow could not be reached: ${(error as Error).message}` };
  }
}

/**
 * Reads what is live now. The live site is open to search engines when its robots.txt names the sitemap; a hidden
 * build's robots.txt keeps them out and names none. A site that does not answer, or answers with an error, is
 * "unknown", which is not the same as hidden: nothing is sent then.
 */
export async function readLive(site: Site, get: typeof fetch = fetch): Promise<Noted> {
  const sitemap = `${site.url}sitemap.xml`;
  try {
    const robots = await get(`${new URL(site.url).origin}/robots.txt`, { signal: AbortSignal.timeout(20_000) });
    if (robots.status === 404 || robots.status === 410) return { live: 'none' };
    if (!robots.ok) return { live: 'unknown', why: `robots.txt answered HTTP ${robots.status}` };
    if (!(await robots.text()).split('\n').some(line => line.trim() === `Sitemap: ${sitemap}`)) return { live: 'none' };
    const response = await get(sitemap, { signal: AbortSignal.timeout(20_000) });
    return response.ok ? { live: 'open', sitemap: await response.text() } : { live: 'unknown', why: `sitemap.xml answered HTTP ${response.status}` };
  } catch (error) {
    return { live: 'unknown', why: (error as Error).message };
  }
}

/**
 * Why the built folder must not be announced, or undefined when it may. Only a build that search engines may read
 * has the key file, and its pages do not say noindex. This looks at the files, not at HELP_URL: the folder may have
 * been built in another shell.
 */
export function builtProblem(site: Site, dist: string): string | undefined {
  const read = (path: string) => (existsSync(join(dist, path)) ? readFileSync(join(dist, path), 'utf8') : undefined);
  const home = read(join(new URL(site.url).pathname, 'index.html'));
  if (home === undefined) return 'There is no built site. Run: bun run build';
  if (read(keyFile(site))?.trim() !== site.indexNowKey) return 'The built site has no IndexNow key file, so it was built with HELP_URL and is hidden from search engines.';
  if (home.includes('<meta name="robots" content="noindex">') || /^Disallow:\s*\/\s*$/m.test(read('robots.txt') ?? '')) return 'The built site asks search engines to stay out (noindex), so it is hidden from them.';
  return undefined;
}

/** What to send for this site, or why nothing is sent. `noted` is what `note` found before the deploy. */
export function plan(site: Site, noted: Noted | undefined, built: string | undefined): { urls: string[]; why: string } {
  if (site.temporary) return { urls: [], why: 'The site is built for a temporary address (HELP_URL), so nothing is sent to search engines.' };
  if (!site.indexNowKey) return { urls: [], why: 'content/site.json has no "indexNowKey", so nothing is sent.' };
  if (built === undefined) return { urls: [], why: 'There is no built sitemap. Run: bun run build' };
  if (!noted) return { urls: [], why: 'Nothing was noted about the live site before the deploy, so what changed is not known. Nothing is sent. Run "bun run indexnow note" before a deploy.' };
  if (noted.live === 'unknown') return { urls: [], why: `The live site could not be read before the deploy (${noted.why}), so what changed is not known. Nothing is sent. Search engines still find the changes in the sitemap.` };
  const urls = changedPages(noted.live === 'open' ? noted.sitemap : undefined, built);
  if (!urls.length) return { urls, why: 'No page changed since the sitemap that was live. Nothing to send.' };
  return { urls, why: noted.live === 'none' ? `The live site was hidden from search engines or had no sitemap, so all ${urls.length} pages are sent.` : `${urls.length} pages are new, changed or gone since the sitemap that was live.` };
}

/** `note`: writes down what is live now, for the send after the deploy. Returns what it found, in words. */
export async function note(site: Site, places: Places = PLACES): Promise<string> {
  rmSync(places.noted, { force: true });
  if (site.temporary) return 'The site is built for a temporary address (HELP_URL), so nothing is noted.';
  const found = await readLive(site, places.get);
  mkdirSync(join(places.noted, '..'), { recursive: true });
  writeFileSync(places.noted, JSON.stringify(found));
  if (found.live === 'open') return `Noted the live sitemap: ${sitemapPages(found.sitemap).size} pages.`;
  return found.live === 'none' ? 'Noted: the live site is hidden from search engines, or has no sitemap.' : `Noted: the live site could not be read (${found.why}).`;
}

function readNoted(path: string): Noted | undefined {
  try {
    return JSON.parse(readFileSync(path, 'utf8')) as Noted;
  } catch {
    return undefined;
  }
}

/**
 * The command without `note`: says what would be sent, and with `really` sends it. Returns what happened, a line
 * at a time. A send uses up what was noted, so a later send cannot compare against a site that is no longer live.
 */
export async function tell(site: Site, really: boolean, places: Places = PLACES): Promise<string[]> {
  const noted = readNoted(places.noted);
  if (really) rmSync(places.noted, { force: true });
  const problem = site.temporary || !site.indexNowKey ? undefined : builtProblem(site, places.dist);
  if (problem) return [`${problem} Nothing is sent.`];
  const builtAt = join(places.dist, new URL(site.url).pathname, 'sitemap.xml');
  const { urls, why } = plan(site, noted, existsSync(builtAt) ? readFileSync(builtAt, 'utf8') : undefined);
  if (!urls.length) return [why];
  const body = indexNowRequest(site, urls);
  if (!really) return [why, `Nothing was sent. With --send, this goes to ${places.endpoint}:\n${JSON.stringify(body, null, 2)}`];
  // The last check: the deploy went out, and what is live is the open build. Only that build has the key file.
  const key = await places
    .get(body.keyLocation, { signal: AbortSignal.timeout(20_000) })
    .then(response => (response.ok ? response.text() : undefined))
    .catch(() => undefined);
  if (key?.trim() !== site.indexNowKey) return [why, `The live site does not serve the key file at ${body.keyLocation}, so it is hidden from search engines or the deploy has not gone out. Nothing is sent.`];
  return [why, (await send(body, places.endpoint)).message];
}

if (import.meta.main) {
  try {
    const { site } = loadContent();
    if (process.argv.includes('note')) console.log(await note(site));
    else console.log((await tell(site, process.argv.includes('--send'))).join('\n'));
  } catch (error) {
    // Never fail a deploy over this.
    console.log(`IndexNow was skipped: ${(error as Error).message}`);
  }
}
