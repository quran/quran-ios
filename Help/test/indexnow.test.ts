import { afterAll, beforeEach, describe, expect, test } from 'bun:test';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { build } from '../src/build.ts';
import { checkContent, loadContent } from '../src/content.ts';
import { builtProblem, changedPages, indexNowRequest, keyFile, note, plan, readLive, send, sitemapPages, tell, type Noted, type Places } from '../src/indexnow.ts';
import { siteMap } from '../src/render.ts';

// The tests describe the site at its own address, whatever address this machine or CI builds it for.
delete process.env.HELP_URL;

const content = loadContent();
const { site } = content;
const topics = ['sign-in', 'sign-out', 'notes'].map(id => content.byId.get(id)!);
const OLD = '2026-11-03T09:15:00+02:00';
const NEW = '2026-12-29T07:05:00+03:00';
/** A sitemap of the home page and 3 topics, with the dates given by page. */
const mapOf = (dates: Record<string, string>, pages = topics) => siteMap([{ ...content, topics: pages, updated: new Map(Object.entries(dates)) }]);
const before = mapOf({ '': OLD, 'sign-in': OLD, 'sign-out': OLD });
const open: Noted = { live: 'open', sitemap: before };

// A stand-in for the network: one local server that plays the live site and IndexNow. Nothing leaves this machine.
const live = { robots: '', robotsStatus: 200, key: true, answer: 200 };
const seen: { type: string | null; body: { urlList: string[] } }[] = [];
const server = Bun.serve({
  port: 0,
  async fetch(request) {
    const { pathname } = new URL(request.url);
    if (pathname === '/robots.txt') return new Response(live.robots, { status: live.robotsStatus });
    if (pathname === '/help/sitemap.xml') return new Response(before);
    if (pathname === `/${keyFile(site)}` && live.key) return new Response(site.indexNowKey!);
    if (pathname === '/indexnow' && request.method === 'POST') {
      seen.push({ type: request.headers.get('content-type'), body: (await request.json()) as { urlList: string[] } });
      return new Response(null, { status: live.answer });
    }
    return new Response('Not found', { status: 404 });
  },
});
const local = { ...site, url: `http://localhost:${server.port}/help/` };
const endpoint = `http://localhost:${server.port}/indexnow`;
const OPEN_ROBOTS = `User-agent: *\nAllow: /\n\nSitemap: ${local.url}sitemap.xml\n`;
const HIDDEN_ROBOTS = 'User-agent: *\nDisallow: /\n';

const folder = mkdtempSync(join(tmpdir(), 'help-indexnow-'));
afterAll(() => {
  void server.stop(true);
  rmSync(folder, { recursive: true, force: true });
});
const places: Places = { dist: join(folder, 'dist'), noted: join(folder, 'noted/live.json'), endpoint, get: fetch };
/** Writes a built folder by hand: an open build, or one that is hidden in the way named. */
const builtFolder = (sitemap: string, hidden?: 'no key file' | 'noindex') => {
  rmSync(places.dist, { recursive: true, force: true });
  mkdirSync(join(places.dist, 'help'), { recursive: true });
  writeFileSync(join(places.dist, 'help/index.html'), `<html><head>${hidden ? '<meta name="robots" content="noindex">' : ''}</head></html>`);
  writeFileSync(join(places.dist, 'help/sitemap.xml'), sitemap);
  writeFileSync(join(places.dist, 'robots.txt'), hidden ? HIDDEN_ROBOTS : OPEN_ROBOTS);
  if (hidden !== 'no key file') writeFileSync(join(places.dist, keyFile(site)), site.indexNowKey!);
};
const noted = (what: Noted) => {
  mkdirSync(join(places.noted, '..'), { recursive: true });
  writeFileSync(places.noted, JSON.stringify(what));
};
beforeEach(() => {
  Object.assign(live, { robots: OPEN_ROBOTS, robotsStatus: 200, key: true, answer: 200 });
  seen.length = 0;
  rmSync(places.noted, { force: true });
});

describe('the pages to tell search engines about', () => {
  test('are read from a sitemap with their dates', () => {
    expect([...sitemapPages(before)]).toEqual([
      [site.url, OLD],
      [`${site.url}sign-in`, OLD],
      [`${site.url}sign-out`, OLD],
      [`${site.url}notes`, ''],
    ]);
  });

  test('are none when no page changed', () => {
    expect(changedPages(before, before)).toEqual([]);
  });

  test('are the pages with a new date, the new pages and the pages that are gone', () => {
    const after = mapOf({ '': NEW, 'sign-in': NEW, 'sign-out': OLD }, [topics[0]!, topics[1]!, content.byId.get('new-phone')!]);
    expect(changedPages(before, after)).toEqual([site.url, `${site.url}sign-in`, `${site.url}new-phone`, `${site.url}notes`]);
  });

  test('are every page when no sitemap was live', () => {
    expect(changedPages(undefined, before)).toEqual([site.url, `${site.url}sign-in`, `${site.url}sign-out`, `${site.url}notes`]);
  });
});

describe('what is sent', () => {
  test('is nothing from a temporary address', () => {
    const moved = { ...site, url: 'https://quran-ios-help.example.workers.dev/help/', temporary: true };
    expect(plan(moved, { live: 'none' }, before)).toEqual({ urls: [], why: 'The site is built for a temporary address (HELP_URL), so nothing is sent to search engines.' });
  });

  test('is nothing without a key, without a build, or when no page changed', () => {
    expect(plan({ ...site, indexNowKey: undefined }, { live: 'none' }, before).urls).toEqual([]);
    expect(plan(site, { live: 'none' }, undefined).urls).toEqual([]);
    expect(plan(site, open, before)).toEqual({ urls: [], why: 'No page changed since the sitemap that was live. Nothing to send.' });
  });

  test('is every page on the deploy that lets search engines in, and then only what changed', () => {
    expect(plan(site, { live: 'none' }, before).urls.length).toBe(4);
    expect(plan(site, open, mapOf({ '': OLD, 'sign-in': OLD, 'sign-out': NEW })).urls).toEqual([`${site.url}sign-out`]);
  });

  test('is nothing when the live site could not be read, or was not looked at: that is not the same as hidden', () => {
    const unread = plan(site, { live: 'unknown', why: 'robots.txt answered HTTP 503' }, before);
    expect(unread.urls).toEqual([]);
    expect(unread.why).toContain('could not be read before the deploy (robots.txt answered HTTP 503)');
    const unseen = plan(site, undefined, before);
    expect(unseen.urls).toEqual([]);
    expect(unseen.why).toContain('Nothing was noted about the live site');
  });

  test('names the hostname, the key, the key file at the top of the hostname, and the addresses', () => {
    expect(site.indexNowKey).toMatch(/^[0-9a-f]{32}$/);
    expect(indexNowRequest(site, [`${site.url}sign-in`])).toEqual({ host: 'ios.quran.app', key: site.indexNowKey!, keyLocation: `https://ios.quran.app/${site.indexNowKey}.txt`, urlList: ['https://ios.quran.app/help/sign-in'] });
  });

  test('goes as one request, as JSON', async () => {
    const body = indexNowRequest(site, [site.url, `${site.url}sign-in`]);
    expect(await send(body, endpoint)).toEqual({ ok: true, message: 'IndexNow took 2 addresses (HTTP 200).' });
    expect(seen).toEqual([{ type: 'application/json; charset=utf-8', body }]);
    // 202 is how IndexNow answers the first request, before it has read the key file.
    live.answer = 202;
    expect((await send(body, endpoint)).ok).toBe(true);
  });

  test('that is refused or cannot be delivered is reported, and nothing fails', async () => {
    live.answer = 403;
    const body = indexNowRequest(site, [site.url]);
    expect(await send(body, endpoint)).toEqual({ ok: false, message: 'IndexNow did not take the addresses: HTTP 403, the key file was not found at the top of the hostname, or does not hold the key.' });
    // Nothing listens on port 1.
    const lost = await send(body, 'http://localhost:1/indexnow');
    expect(lost.ok).toBe(false);
    expect(lost.message).toStartWith('IndexNow could not be reached');
  });
});

describe('what is live before a deploy', () => {
  test('is open when its robots.txt names the sitemap', async () => {
    expect(await readLive(local)).toEqual(open);
  });

  test('is hidden when its robots.txt keeps search engines out, or there is none', async () => {
    live.robots = HIDDEN_ROBOTS;
    expect(await readLive(local)).toEqual({ live: 'none' });
    live.robotsStatus = 404;
    expect(await readLive(local)).toEqual({ live: 'none' });
  });

  test('is unknown when the site answers with an error or not at all', async () => {
    live.robotsStatus = 503;
    expect(await readLive(local)).toEqual({ live: 'unknown', why: 'robots.txt answered HTTP 503' });
    // Nothing listens on port 1.
    expect((await readLive({ ...site, url: 'http://localhost:1/help/' })).live).toBe('unknown');
  });
});

describe('bun run indexnow note', () => {
  const read = () => JSON.parse(readFileSync(places.noted, 'utf8')) as Noted;

  test('writes down the live sitemap', async () => {
    expect(await note(local, places)).toBe('Noted the live sitemap: 4 pages.');
    expect(read()).toEqual(open);
  });

  test('writes down that the live site is hidden, and that it could not be read, as two different things', async () => {
    live.robots = HIDDEN_ROBOTS;
    expect(await note(local, places)).toBe('Noted: the live site is hidden from search engines, or has no sitemap.');
    expect(read()).toEqual({ live: 'none' });
    live.robotsStatus = 503;
    expect(await note(local, places)).toBe('Noted: the live site could not be read (robots.txt answered HTTP 503).');
    expect(read()).toEqual({ live: 'unknown', why: 'robots.txt answered HTTP 503' });
  });

  test('for a temporary address notes nothing, and clears what an earlier run noted', async () => {
    noted(open);
    expect(await note({ ...local, temporary: true }, places)).toContain('temporary address');
    expect(existsSync(places.noted)).toBe(false);
  });
});

describe('bun run indexnow --send', () => {
  const after = mapOf({ '': NEW, 'sign-in': NEW, 'sign-out': OLD });

  test('sends what changed since the note, and then forgets the note', async () => {
    builtFolder(after);
    noted(open);
    const said = await tell(local, true, places);
    expect(said).toEqual(['2 pages are new, changed or gone since the sitemap that was live.', 'IndexNow took 2 addresses (HTTP 200).']);
    expect(seen.map(request => request.body.urlList)).toEqual([[site.url, `${site.url}sign-in`]]);
    expect(existsSync(places.noted)).toBe(false);
    // A second send has nothing to compare with, so it sends nothing.
    expect((await tell(local, true, places))[0]).toContain('Nothing was noted about the live site');
    expect(seen.length).toBe(1);
  });

  test('sends every page when the live site was hidden: the deploy that lets search engines in', async () => {
    builtFolder(after);
    noted({ live: 'none' });
    expect((await tell(local, true, places))[0]).toBe('The live site was hidden from search engines or had no sitemap, so all 4 pages are sent.');
    expect(seen.map(request => request.body.urlList.length)).toEqual([4]);
  });

  test('sends nothing when the live site could not be read before the deploy', async () => {
    builtFolder(after);
    live.robotsStatus = 503;
    await note(local, places);
    live.robotsStatus = 200;
    const said = await tell(local, true, places);
    expect(said.length).toBe(1);
    expect(said[0]).toContain('could not be read before the deploy');
    expect(seen).toEqual([]);
    expect(existsSync(places.noted)).toBe(false);
  });

  test('sends nothing for a build that is hidden from search engines, whatever the shell says now', async () => {
    // The way it goes wrong by hand: a hidden build, then this command in a shell without HELP_URL.
    expect(local.temporary).toBeUndefined();
    for (const hidden of ['no key file', 'noindex'] as const) {
      builtFolder(after, hidden);
      noted({ live: 'none' });
      const said = await tell(local, true, places);
      expect(said.length).toBe(1);
      expect(said[0]).toContain('hidden from');
      expect(said[0]).toEndWith('Nothing is sent.');
    }
    expect(seen).toEqual([]);
    // Without --send it says the same.
    expect((await tell(local, false, places))[0]).toEndWith('Nothing is sent.');
  });

  test('sends nothing while the live site does not serve the key file: the deploy has not gone out, or went out hidden', async () => {
    builtFolder(after);
    noted({ live: 'none' });
    live.key = false;
    const said = await tell(local, true, places);
    expect(said[1]).toContain('does not serve the key file');
    expect(seen).toEqual([]);
  });

  test('sends nothing with HELP_URL set', async () => {
    builtFolder(after);
    noted({ live: 'none' });
    expect(await tell({ ...local, temporary: true }, true, places)).toEqual(['The site is built for a temporary address (HELP_URL), so nothing is sent to search engines.']);
    expect(seen).toEqual([]);
  });

  test('without --send says what would go, sends nothing and keeps the note', async () => {
    builtFolder(after);
    noted(open);
    const said = await tell(local, false, places);
    expect(said[1]).toStartWith(`Nothing was sent. With --send, this goes to ${endpoint}:`);
    expect(said[1]).toContain(`"${site.url}sign-in"`);
    expect(seen).toEqual([]);
    expect(existsSync(places.noted)).toBe(true);
  });
});

describe('the key', () => {
  const built = async (read: (out: string) => void) => {
    const out = mkdtempSync(join(tmpdir(), 'help-build-'));
    const log = console.log;
    console.log = () => {};
    try {
      await build(out, undefined, true, new Map());
      read(out);
    } finally {
      console.log = log;
      rmSync(out, { recursive: true, force: true });
    }
  };

  test('is in a file at the top of the hostname, which holds the key and nothing else', async () => {
    await built(out => {
      expect(readFileSync(join(out, keyFile(site)), 'utf8')).toBe(site.indexNowKey!);
      // A real build for the site's own address is one that may be announced.
      expect(builtProblem(site, out)).toBeUndefined();
    });
  });

  test('has no file at a temporary address, and that build is never announced', async () => {
    process.env.HELP_URL = 'https://ios.quran.app/help/';
    try {
      await built(out => {
        expect(existsSync(join(out, keyFile(site)))).toBe(false);
        expect(readFileSync(join(out, 'robots.txt'), 'utf8')).toBe('User-agent: *\nDisallow: /\n');
        // Read with the site as a shell without HELP_URL sees it.
        expect(builtProblem(site, out)).toContain('has no IndexNow key file');
      });
    } finally {
      delete process.env.HELP_URL;
    }
  });

  test('that IndexNow would refuse is reported', () => {
    expect(checkContent({ ...content, site: { ...site, indexNowKey: 'short' } }).join('\n')).toContain('"indexNowKey" is 8 to 128 letters, digits and hyphens');
  });
});

describe('the deploy job', () => {
  const steps = readFileSync(join(import.meta.dirname, '../../.github/workflows/help.yml'), 'utf8').split(/\n {6}- /);
  const step = (name: string) => steps.find(text => text.startsWith(`name: ${name}\n`))!;
  const deploy = steps.findIndex(text => text.startsWith('name: Deploy\n'));

  test('tells search engines after the deploy, never for a temporary address, and cannot fail over it', () => {
    const say = step('Tell search engines what changed');
    expect(steps.indexOf(say)).toBeGreaterThan(deploy);
    expect(steps.indexOf(step('Note what is live'))).toBeLessThan(deploy);
    for (const text of [say, step('Note what is live')]) {
      expect(text).toContain("vars.HELP_URL == ''");
      expect(text).toContain("github.event_name == 'push' && github.ref == 'refs/heads/main' && github.repository == 'quran/quran-ios'");
      expect(text).toContain('continue-on-error: true');
      expect(text).not.toContain('secrets.');
    }
    expect(step('Note what is live')).toContain('run: bun run indexnow note');
    expect(say).toContain('run: bun run indexnow --send');
  });
});
