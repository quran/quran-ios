import { describe, expect, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { HELP_DIR, checkContent, loadContent } from '../src/content.ts';
import { plain } from '../src/inline.ts';
import { homePage, notFoundPage, topicPage } from '../src/render.ts';

// What a search engine or an answer engine reads on a page, besides the topic itself: which app the page is about,
// its page data, what sits outside the article, and the page for an address that does not exist.

// The tests describe the site at its own address, whatever address this machine or CI builds it for.
delete process.env.HELP_URL;

const content = loadContent();
const site = { content, base: '/help/' };
const html = topicPage(site, content.byId.get('sign-in')!);

test('every page names the app and who publishes it, with a link to each', () => {
  const line = '<span>For the <a class="ln" href="https://apps.apple.com/app/id1118663303" rel="noopener">Quran app</a> by <a class="ln" href="https://quran.com" rel="noopener">Quran.com</a> on iPhone and iPad, version 3.1.4 and later.</span>';
  for (const page of [html, homePage(site), notFoundPage(site)]) expect(page).toContain(line);
  expect(homePage(site)).toContain('<p>Short answers for the Quran app by Quran.com on iPhone and iPad, with the steps and pictures.</p>');
  expect(homePage(site)).toContain('<meta name="description" content="Short how-to answers for the Quran app by Quran.com on iPhone and iPad:');
});

describe('inside the app, the footer', () => {
  // The script right after the footer, run here with stand-ins for what the browser gives it.
  const script = html.match(/<\/footer>\n<script>(\(function\(\)\{.*?\}\)\(\))<\/script>/s)![1]!;
  const run = (dataset: Record<string, string>) => {
    const links = ['Quran app', 'Quran.com'].map(text => ({ textContent: text, became: undefined as string | undefined, replaceWith(words: string) { this.became = words; } }));
    const asked: string[] = [];
    new Function('document', script)({ documentElement: { dataset }, querySelectorAll: (what: string) => (asked.push(what), links) });
    return { links, asked };
  };

  test('is plain words: each link is replaced by its text, so nothing opens and a screen reader finds no link', () => {
    const { links, asked } = run({ app: '1' });
    expect(asked).toEqual(['footer a.ln']);
    expect(links.map(link => link.became)).toEqual(['Quran app', 'Quran.com']);
  });

  test('keeps its links on the web', () => {
    expect(run({}).links.map(link => link.became)).toEqual([undefined, undefined]);
    // The links are in the page as it is served, which is what a search engine reads.
    expect(html.split('<footer>')[1]).toContain('<a class="ln" href="https://quran.com" rel="noopener">Quran.com</a>');
  });

  test('runs on every page, after the footer it changes', () => {
    for (const page of [html, homePage(site), notFoundPage(site)]) expect(page).toContain(`</div></footer>\n<script>${script}</script>\n</body></html>`);
  });
});

describe('the page data', () => {
  /** Every block of page data in a page, read the way a search engine reads it: the text up to the end of the script element. */
  const blocks = (page: string) => [...page.matchAll(/<script type="application\/ld\+json">(.*?)<\/script>/gs)].map(match => JSON.parse(match[1]!) as Record<string, unknown>);
  const publisher = { '@type': 'Organization', name: 'Quran.com', url: 'https://quran.com' };
  const topic = content.byId.get('sign-in')!;

  test('of a topic says it is an article about the app, from its publisher, and when it changed', () => {
    const dated = { content: { ...content, updated: new Map([['sign-in', '2026-12-29T07:05:00+03:00']]) }, base: '/help/' };
    const [crumbs, article, ...more] = blocks(topicPage(dated, topic));
    expect(crumbs!['@type']).toBe('BreadcrumbList');
    expect(more).toEqual([]);
    expect(article).toEqual({
      '@context': 'https://schema.org',
      '@type': 'Article',
      headline: topic.title,
      description: plain(topic.answer),
      dateModified: '2026-12-29T07:05:00+03:00',
      inLanguage: 'en',
      mainEntityOfPage: { '@type': 'WebPage', '@id': 'https://ios.quran.app/help/sign-in' },
      author: publisher,
      publisher,
      // A plain Thing: a software app would need a price and a rating.
      about: { '@type': 'Thing', name: 'Quran - by Quran.com - قرآن', url: 'https://apps.apple.com/app/id1118663303' },
    });
  });

  test('of a topic has no date where git has none', () => {
    const article = blocks(html)[1]!;
    expect(article['@type']).toBe('Article');
    expect(article).not.toHaveProperty('dateModified');
  });

  test('of a translated topic names its own language and address', () => {
    const translated = loadContent(HELP_DIR, 'ar');
    const article = blocks(topicPage({ content: translated, base: '/help/ar/', root: '/help/' }, translated.byId.get('sign-in')!))[1]!;
    expect(article.inLanguage).toBe('ar');
    expect(article.headline).toBe(translated.byId.get('sign-in')!.title);
    expect(article.mainEntityOfPage).toEqual({ '@type': 'WebPage', '@id': 'https://ios.quran.app/help/ar/sign-in' });
  });

  test('of the home page gives the site its name, at the top of the hostname', () => {
    const shown = [
      { code: 'en', name: 'English', url: content.url, base: '/help/' },
      { code: 'ar', name: 'العربية', url: `${content.url}ar/`, base: '/help/ar/' },
    ];
    expect(blocks(homePage({ ...site, languages: shown }))).toEqual([
      { '@context': 'https://schema.org', '@type': 'WebSite', name: 'Quran iOS help', alternateName: 'ios.quran.app', url: 'https://ios.quran.app/', inLanguage: ['en', 'ar'], publisher },
    ]);
    // One name for the whole site: a translation's home page does not offer another.
    const translated = loadContent(HELP_DIR, 'ar');
    expect(blocks(homePage({ content: translated, base: '/help/ar/', root: '/help/', languages: shown }))).toEqual([]);
    expect(blocks(notFoundPage(site))).toEqual([]);
  });

  test('cannot end its script element or start markup, whatever a title says', () => {
    const nasty = structuredClone(topic);
    nasty.title = 'A </script><script>alert(1)</script> <!-- & <b>title</b>\u2028';
    nasty.answer = 'An answer with </SCRIPT > and <!-- in it.';
    const page = topicPage(site, nasty);
    const [crumbs, article] = blocks(page);
    expect((crumbs!.itemListElement as { name: string }[])[2]!.name).toBe(nasty.title);
    expect(article!.headline).toBe(nasty.title);
    expect(article!.description).toBe(nasty.answer);
    // Between the tags of each block there is no "<", ">" or "&" at all.
    for (const match of page.matchAll(/<script type="application\/ld\+json">(.*?)<\/script>/gs)) expect(match[1]).not.toMatch(/[<>&\u2028]/);
    expect(page).not.toContain('<script>alert(1)</script>');
  });
});

describe('the end of a topic', () => {
  const html = topicPage(site, content.byId.get('sign-in')!);
  const article = html.slice(html.indexOf('<article'), html.indexOf('</article>'));
  const after = html.slice(html.indexOf('<aside class="more">'), html.indexOf('</aside></div></main>'));
  /** What a page says, as a search engine reads it: the text, without the tags and what they carry. */
  const textOf = (markup: string) => markup.replace(/<[^>]*>/g, ' ');

  test('links to the Contact Us form, and Related is short rows', () => {
    expect(after).toContain(`<a class="ln" href="${content.site.contact.form}" rel="noopener">`);
    expect(after).toContain('<a class="row slim" href="/help/new-phone">');
    expect(after.indexOf('class="rel"')).toBeLessThan(after.indexOf('class="tags"'));
    expect(after.indexOf('class="tags"')).toBeLessThan(after.indexOf('class="stuck"'));
  });

  test('is outside the article, so the article is the topic alone', () => {
    expect(html.indexOf('</article>')).toBeLessThan(html.indexOf('<aside class="more">'));
    // Still inside <main>, which the app's search hides as a whole while its results show.
    expect(html.indexOf('</aside>', html.indexOf('<aside class="more">'))).toBeLessThan(html.indexOf('</main>'));
    expect(article).toContain('<h1>');
    expect(article).toContain('class="know"');
    for (const part of ['class="rel"', 'class="row slim"', 'class="tags"', 'class="stuck"']) expect(article).not.toContain(part);
    // No other topic's answer is in the article for a search engine to quote as this topic's.
    for (const id of content.byId.get('sign-in')!.related) expect(textOf(article)).not.toContain(content.byId.get(id)!.title);
  });

  test('says once where to write, and its text says nothing that is true only inside the app', () => {
    expect(after).toContain(
      `<p class="stuck" data-inapp="The form already includes your app version and device."><b>If this page did not solve the problem</b>, <a class="ln" href="${content.site.contact.form}" rel="noopener">write to us</a>. <span class="inweb">The same form opens in the app from <b>Settings › Contact Us</b>, and there it already includes your app version and device.</span></p>`,
    );
    const text = textOf(html);
    expect(text.match(/If this page did not solve the problem/g)?.length).toBe(1);
    expect(text).not.toContain('The form already includes');
    expect(html).not.toContain('class="inapp"');
  });

  test('inside the app shows the app\'s sentence in place of the browser\'s, from the first paint', () => {
    // The page knows it is in the app before it is drawn (the script in its head sets data-app), and the
    // stylesheet does the rest: it hides one sentence and draws the other from the attribute.
    const css = readFileSync(join(HELP_DIR, 'src/styles.css'), 'utf8');
    expect(css).toContain('[data-app] .stuck .inweb{display:none}');
    expect(css).toContain('[data-app] .stuck::after{content:attr(data-inapp)}');
  });

  test('an in-app sentence with a bold label or a link is reported, because an attribute holds plain words', () => {
    const marked = { ...content, site: { ...content.site, strings: { ...content.site.strings, stuckApp: 'The form has your **version**.' } } };
    expect(checkContent(marked).join('\n')).toContain('"stuckApp" is plain words');
  });
});

test('the page for an address that does not exist names no address of its own', () => {
  const shown = [
    { code: 'en', name: 'English', url: content.url, base: '/help/' },
    { code: 'ar', name: 'العربية', url: `${content.url}ar/`, base: '/help/ar/' },
  ];
  const all = { ...site, languages: shown };
  const missing = notFoundPage(all);
  for (const tag of ['rel="canonical"', 'rel="alternate"', 'property="og:url"']) expect(missing).not.toContain(tag);
  expect(missing).toContain('<meta name="robots" content="noindex">');
  // It still offers the other language, as a link for the reader.
  expect(missing).toContain('<a class="lang" href="/help/ar/" lang="ar" hreflang="ar">العربية</a>');
  // Every real page keeps all three.
  for (const real of [homePage(all), topicPage(all, content.byId.get('sign-in')!)]) {
    expect(real).toContain('<link rel="canonical" href="https://ios.quran.app/help/');
    expect(real.match(/<link rel="alternate" hreflang="/g)?.length).toBe(3);
    expect(real).toContain('<meta property="og:url" content="https://ios.quran.app/help/');
  }
});
