import { describe, expect, test } from 'bun:test';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { build } from '../src/build.ts';
import { HELP_DIR, loadContent, servedFile } from '../src/content.ts';
import { KEEP, headerRules, headersFile, headersFor, parseHeaders } from '../src/headers.ts';
import { homePage, topicPage } from '../src/render.ts';

// The tests describe the site at its own address, whatever address this machine or CI builds it for.
delete process.env.HELP_URL;

const content = loadContent();
const site = { content, base: '/help/' };
const rules = headerRules('/help/', ['/help/', '/help/ar/']);

describe('the headers the host adds', () => {
  test('are written as the host reads them: a path, then its headers indented under it', () => {
    expect(headersFile(rules)).toBe(
      [
        '# Written by the build: see Help/src/headers.ts.',
        '/help/img/*',
        '  Cache-Control: public, max-age=31536000, immutable',
        '/help/assets/fonts/*.woff2',
        '  Cache-Control: public, max-age=31536000, immutable',
        '/help/search.json',
        '  X-Robots-Tag: noindex',
        '/help/ar/search.json',
        '  X-Robots-Tag: noindex',
        '',
      ].join('\n'),
    );
  });

  test('stay inside what the host accepts: 100 rules, 2,000 characters a line, 1 * in a path', () => {
    expect(rules.length).toBeLessThanOrEqual(100);
    for (const line of headersFile(rules).split('\n')) expect(line.length).toBeLessThanOrEqual(2000);
    for (const rule of rules) expect(rule.path.split('*').length).toBeLessThanOrEqual(2);
  });

  // Read back from the file's text, as the preview does.
  const at = (path: string) => headersFor(parseHeaders(headersFile(rules)), path);

  test('let a browser keep pictures, clips and fonts, whose addresses change with their contents', () => {
    for (const path of ['/help/img/sign-in-1.jpg', '/help/img/ar-sign-in-1.jpg', '/help/img/app-icon-navy-gold.png', '/help/img/repeat.mp4', '/help/assets/fonts/readex-pro-latin.woff2', '/help/assets/fonts/readex-pro-arabic.woff2']) {
      expect(`${path}: ${at(path)['Cache-Control']}`).toBe(`${path}: ${KEEP}`);
    }
  });

  test('leave everything whose address stays the same to the host, which has a browser ask before each use', () => {
    for (const path of ['/help/', '/help/sign-in', '/help/ar/', '/help/ar/sign-in', '/help/search.json', '/help/ar/search.json', '/help/assets/styles.css', '/help/assets/app.js', '/help/assets/card.jpg', '/help/assets/fonts/OFL.txt', '/help/sitemap.xml', '/robots.txt', '/favicon.ico', '/help/images/x.jpg']) {
      expect(`${path}: ${at(path)['Cache-Control']}`).toBe(`${path}: undefined`);
    }
  });

  test('keep the search data of each language out of search engines, and nothing else', () => {
    expect(at('/help/search.json')).toEqual({ 'X-Robots-Tag': 'noindex' });
    expect(at('/help/ar/search.json')).toEqual({ 'X-Robots-Tag': 'noindex' });
    for (const path of ['/help/', '/help/sign-in', '/help/ar/sign-in', '/help/sitemap.xml', '/help/img/sign-in-1.jpg', '/help/research.json']) expect(at(path)).not.toHaveProperty('X-Robots-Tag');
  });

  test('follow the path the site is served under', () => {
    expect(headerRules('/', ['/', '/ar/']).map(rule => rule.path)).toEqual(['/img/*', '/assets/fonts/*.woff2', '/search.json', '/ar/search.json']);
  });
});

describe('an address a browser may keep', () => {
  const [file] = Object.keys(content.media.files).filter(name => name.endsWith('.jpg'));
  const sum = content.media.files[file!]!.sha256;

  test('of a picture carries the start of its checksum, so a picture taken again has a new address', () => {
    expect(servedFile(content, file!)).toBe(`${file}?v=${sum.slice(0, 8)}`);
    const retaken = { ...content, media: { ...content.media, files: { ...content.media.files, [file!]: { ...content.media.files[file!]!, sha256: 'f'.repeat(64) } } } };
    expect(servedFile(retaken, file!)).toBe(`${file}?v=ffffffff`);
    // A file the media list does not have keeps its bare name; the content check reports it.
    expect(servedFile(content, 'no-such.jpg')).toBe('no-such.jpg');
  });

  test('is what every page names: pictures, clips with their stills, screen maps, button pictures and app icons', () => {
    const pages = [homePage(site), ...content.topics.map(topic => topicPage(site, topic))].join('');
    const named = [...pages.matchAll(/(?:src|href|poster)="\/help\/img\/([^"]+)"/g)].map(match => match[1]!);
    expect(named.length).toBeGreaterThan(200);
    for (const name of named) {
      const [bare, version] = name.split('?v=');
      expect(`${name}: ${version}`).toBe(`${name}: ${content.media.files[bare!]?.sha256.slice(0, 8)}`);
    }
    // The app icons the script can swap in are named the same way.
    const icons = JSON.parse(/data-icons="([^"]*)"/.exec(pages)![1]!.replace(/&quot;/g, '"')) as Record<string, string>;
    for (const name of Object.values(icons)) expect(name).toMatch(/^app-icon-[a-z-]+\.png\?v=[0-9a-f]{8}$/);
    expect(pages.match(/<video[^>]* src="\/help\/img\/[^"]+\.mp4\?v=[0-9a-f]{8}" poster="\/help\/img\/[^"]+-still\.jpg\?v=[0-9a-f]{8}"/g)?.length).toBeGreaterThan(0);
  });

  test('is what an Arabic page names too, with the checksum of the picture it shows: its own, or the English one', () => {
    const arabic = loadContent(HELP_DIR, 'ar');
    const translated = { content: arabic, base: '/help/ar/', root: '/help/' };
    const pages = [homePage(translated), ...arabic.topics.map(topic => topicPage(translated, topic))].join('');
    const named = [...pages.matchAll(/(?:src|href|poster)="\/help\/img\/([^"]+)"/g)].map(match => match[1]!);
    expect(named.length).toBeGreaterThan(200);
    for (const name of named) {
      const [bare, version] = name.split('?v=');
      expect(`${name}: ${version}`).toBe(`${name}: ${arabic.media.files[bare!]?.sha256.slice(0, 8)}`);
    }
    // Both kinds are there: pictures taken again in Arabic, and English ones not yet taken again.
    expect(named.some(name => name.startsWith('ar-'))).toBe(true);
    expect(named.some(name => /^[a-z]+-[^"]*\.jpg/.test(name) && !name.startsWith('ar-'))).toBe(true);
  });

  test('of a font is the same in the page and in the stylesheet, so the font loads once', async () => {
    const out = mkdtempSync(join(tmpdir(), 'help-build-'));
    const log = console.log;
    console.log = () => {};
    try {
      await build(out, undefined, true, new Map());
      const css = readFileSync(join(out, 'help/assets/styles.css'), 'utf8');
      const inCss = [...css.matchAll(/url\(fonts\/([^)]+)\)/g)].map(match => match[1]!);
      expect(inCss.map(name => name.replace(/\?v=[0-9a-f]{8}$/, ''))).toEqual(['readex-pro-latin.woff2', 'readex-pro-latin-ext.woff2', 'readex-pro-arabic.woff2']);
      for (const name of inCss) expect(name).toMatch(/\?v=[0-9a-f]{8}$/);
      expect(readFileSync(join(out, 'help/sign-in.html'), 'utf8')).toContain(`<link rel="preload" as="font" type="font/woff2" crossorigin href="/help/assets/fonts/${inCss[0]}">`);
      expect(readFileSync(join(out, 'help/ar/sign-in.html'), 'utf8')).toContain(`<link rel="preload" as="font" type="font/woff2" crossorigin href="/help/assets/fonts/${inCss[2]}">`);
      // The files keep their names; only the addresses the pages use carry the checksum.
      expect(Bun.file(join(out, 'help/assets/fonts/readex-pro-latin.woff2')).size).toBeGreaterThan(0);
      // The rules are at the top of the folder, where the host looks for them.
      expect(readFileSync(join(out, '_headers'), 'utf8')).toBe(headersFile(rules));
    } finally {
      console.log = log;
      rmSync(out, { recursive: true, force: true });
    }
  });
});
