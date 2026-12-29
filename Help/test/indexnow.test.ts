import { afterAll, describe, expect, test } from 'bun:test';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { build } from '../src/build.ts';
import { checkContent, loadContent } from '../src/content.ts';
import { changedPages, indexNowRequest, keyFile, liveSitemap, plan, send, sitemapPages } from '../src/indexnow.ts';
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

// A stand-in for the network: one local server that plays the live site and IndexNow. Nothing leaves this machine.
const seen: { path: string; type: string | null; body: unknown }[] = [];
let robots = '';
let answer = 200;
const server = Bun.serve({
  port: 0,
  async fetch(request) {
    const { pathname } = new URL(request.url);
    if (pathname === '/robots.txt') return new Response(robots);
    if (pathname === '/help/sitemap.xml') return new Response(before);
    if (pathname === '/indexnow' && request.method === 'POST') {
      seen.push({ path: pathname, type: request.headers.get('content-type'), body: await request.json() });
      return new Response(null, { status: answer });
    }
    return new Response('Not found', { status: 404 });
  },
});
afterAll(() => void server.stop(true));
const local = { ...site, url: `http://localhost:${server.port}/help/` };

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
    expect(plan(moved, undefined, before)).toEqual({ urls: [], why: 'The site is built for a temporary address (HELP_URL), so nothing is sent to search engines.' });
  });

  test('is nothing without a key, without a build, or when no page changed', () => {
    expect(plan({ ...site, indexNowKey: undefined }, undefined, before).urls).toEqual([]);
    expect(plan(site, undefined, undefined).urls).toEqual([]);
    expect(plan(site, before, before)).toEqual({ urls: [], why: 'No page changed since the sitemap that was live. Nothing to send.' });
  });

  test('is every page on the first deploy that lets search engines in, and then only what changed', () => {
    expect(plan(site, undefined, before).urls.length).toBe(4);
    expect(plan(site, before, mapOf({ '': OLD, 'sign-in': OLD, 'sign-out': NEW })).urls).toEqual([`${site.url}sign-out`]);
  });

  test('names the hostname, the key, the key file at the top of the hostname, and the addresses', () => {
    expect(site.indexNowKey).toMatch(/^[0-9a-f]{32}$/);
    expect(indexNowRequest(site, [`${site.url}sign-in`])).toEqual({ host: 'ios.quran.app', key: site.indexNowKey!, keyLocation: `https://ios.quran.app/${site.indexNowKey}.txt`, urlList: ['https://ios.quran.app/help/sign-in'] });
  });

  test('goes as one request, as JSON', async () => {
    seen.length = 0;
    answer = 200;
    const body = indexNowRequest(site, [site.url, `${site.url}sign-in`]);
    const result = await send(body, `http://localhost:${server.port}/indexnow`);
    expect(result).toEqual({ ok: true, message: 'IndexNow took 2 addresses (HTTP 200).' });
    expect(seen).toEqual([{ path: '/indexnow', type: 'application/json; charset=utf-8', body }]);
    // 202 is how IndexNow answers the first request, before it has read the key file.
    answer = 202;
    expect((await send(body, `http://localhost:${server.port}/indexnow`)).ok).toBe(true);
  });

  test('that is refused or cannot be delivered is reported, and nothing fails', async () => {
    answer = 403;
    const body = indexNowRequest(site, [site.url]);
    expect(await send(body, `http://localhost:${server.port}/indexnow`)).toEqual({ ok: false, message: 'IndexNow did not take the addresses: HTTP 403, the key file was not found at the top of the hostname, or does not hold the key.' });
    // Nothing listens on port 1.
    const lost = await send(body, 'http://localhost:1/indexnow');
    expect(lost.ok).toBe(false);
    expect(lost.message).toStartWith('IndexNow could not be reached');
  });
});

describe('the sitemap that is live', () => {
  test('counts when the live site is open to search engines', async () => {
    robots = `User-agent: *\nAllow: /\n\nSitemap: ${local.url}sitemap.xml\n`;
    expect(await liveSitemap(local)).toBe(before);
  });

  test('does not count while the live site keeps search engines out, or is not there', async () => {
    robots = 'User-agent: *\nDisallow: /\n';
    expect(await liveSitemap(local)).toBeUndefined();
    expect(await liveSitemap({ ...site, url: 'http://localhost:1/help/' })).toBeUndefined();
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
    await built(out => expect(readFileSync(join(out, keyFile(site)), 'utf8')).toBe(site.indexNowKey!));
  });

  test('has no file at a temporary address', async () => {
    process.env.HELP_URL = 'https://quran-ios-help.example.workers.dev/help/';
    try {
      await built(out => {
        expect(existsSync(join(out, keyFile(site)))).toBe(false);
        expect(readFileSync(join(out, 'robots.txt'), 'utf8')).toBe('User-agent: *\nDisallow: /\n');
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
    const tell = step('Tell search engines what changed');
    expect(steps.indexOf(tell)).toBeGreaterThan(deploy);
    expect(steps.indexOf(step('Note what is live'))).toBeLessThan(deploy);
    for (const text of [tell, step('Note what is live')]) {
      expect(text).toContain("vars.HELP_URL == ''");
      expect(text).toContain("github.event_name == 'push' && github.ref == 'refs/heads/main' && github.repository == 'quran/quran-ios'");
      expect(text).toContain('continue-on-error: true');
      expect(text).not.toContain('secrets.');
    }
    expect(tell).toContain('run: bun run indexnow --send');
  });
});
