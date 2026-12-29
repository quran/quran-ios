// Tells search engines which pages changed, so they read them again within minutes and not days. It uses IndexNow
// (https://www.indexnow.org): one request with a list of addresses, which Bing, Yandex, Naver, Seznam and others
// share. Google does not take part; it reads sitemap.xml.
//
//   bun run indexnow note      before a deploy: save the sitemap that is live now
//   bun run indexnow           say what would be sent. Sends nothing.
//   bun run indexnow --send    after a deploy: send the addresses that changed
//
// What changed is the difference between two sitemaps: the one that was live before the deploy, and the one just
// built. A page counts when its date differs, when it is new, or when it is gone. IndexNow asks for changed pages
// only, so a deploy that changed no topic sends nothing. When no sitemap was live and open to search engines, such
// as on the first deploy that lets them in, every page is sent.
//
// The key in content/site.json is not a secret. IndexNow reads it from a file at the top of the hostname, which the
// build writes, to check that the list comes from the site itself.
//
// Nothing is ever sent from a temporary address (HELP_URL). And nothing here can fail a deploy: a request that
// does not go through is reported, and the command still ends well.

import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { HELP_DIR, loadContent } from './content.ts';
import type { Site } from './types.ts';

/** Any IndexNow address passes the list on to every search engine that takes part. */
export const ENDPOINT = 'https://api.indexnow.org/indexnow';

/** Where `note` keeps the sitemap that was live before a deploy. Not in git. */
const NOTED = join(HELP_DIR, '.indexnow/live-sitemap.xml');

/** The name of the key file at the top of the hostname. */
export const keyFile = (site: Site) => `${site.indexNowKey}.txt`;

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
 * The sitemap that is live now, if the live site is open to search engines: its robots.txt then names the sitemap.
 * A site that is hidden, or not there yet, gives undefined, and so does any failure.
 */
export async function liveSitemap(site: Site, get: typeof fetch = fetch): Promise<string | undefined> {
  try {
    const sitemap = `${site.url}sitemap.xml`;
    const robots = await get(`${new URL(site.url).origin}/robots.txt`, { signal: AbortSignal.timeout(20_000) });
    if (!robots.ok || !(await robots.text()).split('\n').some(line => line.trim() === `Sitemap: ${sitemap}`)) return undefined;
    const response = await get(sitemap, { signal: AbortSignal.timeout(20_000) });
    return response.ok ? await response.text() : undefined;
  } catch {
    return undefined;
  }
}

/** What to send for this site, or why nothing is sent. */
export function plan(site: Site, live: string | undefined, built: string | undefined): { urls: string[]; why: string } {
  if (site.temporary) return { urls: [], why: 'The site is built for a temporary address (HELP_URL), so nothing is sent to search engines.' };
  if (!site.indexNowKey) return { urls: [], why: 'content/site.json has no "indexNowKey", so nothing is sent.' };
  if (built === undefined) return { urls: [], why: 'There is no built sitemap. Run: bun run build' };
  const urls = changedPages(live, built);
  if (!urls.length) return { urls, why: 'No page changed since the sitemap that was live. Nothing to send.' };
  return { urls, why: live === undefined ? `No sitemap was live and open to search engines, so all ${urls.length} pages are sent.` : `${urls.length} pages are new, changed or gone since the sitemap that was live.` };
}

if (import.meta.main) {
  try {
    const { site } = loadContent();
    if (process.argv.includes('note')) {
      const live = site.temporary ? undefined : await liveSitemap(site);
      rmSync(NOTED, { force: true });
      if (live !== undefined) {
        mkdirSync(join(NOTED, '..'), { recursive: true });
        writeFileSync(NOTED, live);
      }
      console.log(live === undefined ? 'No sitemap is live and open to search engines.' : `Saved the live sitemap: ${sitemapPages(live).size} pages.`);
    } else {
      const builtAt = join(HELP_DIR, 'dist', new URL(site.url).pathname, 'sitemap.xml');
      const { urls, why } = plan(site, existsSync(NOTED) ? readFileSync(NOTED, 'utf8') : undefined, existsSync(builtAt) ? readFileSync(builtAt, 'utf8') : undefined);
      console.log(why);
      if (urls.length && process.argv.includes('--send')) console.log((await send(indexNowRequest(site, urls))).message);
      else if (urls.length) console.log(`Nothing was sent. With --send, this goes to ${ENDPOINT}:\n${JSON.stringify(indexNowRequest(site, urls), null, 2)}`);
    }
  } catch (error) {
    // Never fail a deploy over this.
    console.log(`IndexNow was skipped: ${(error as Error).message}`);
  }
}
