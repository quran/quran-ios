import { describe, expect, test } from 'bun:test';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { build } from '../src/build.ts';
import { HELP_DIR, checkContent, checkTranslation, languages, loadContent, localFile, topicMedia, topicText, type Content } from '../src/content.ts';
import { inline, plain } from '../src/inline.ts';
import { homePage, notFoundPage, searchData, siteMap, themeCss, topicPage } from '../src/render.ts';
import { formatTopic } from '../src/topic.ts';
import type { Topic } from '../src/types.ts';

// The tests describe the site at its own address, whatever address this machine or CI builds it for.
delete process.env.HELP_URL;

const content = loadContent();
const site = { content, base: '/help/' };
const draw = { base: '/help/', root: '/help/', buttons: { ribbon: 'btn-ribbon.png' } };

describe('the help content', () => {
  test('has nothing wrong with it', () => {
    expect(checkContent(content)).toEqual([]);
  });

  test('is written in the one form the tools write', () => {
    for (const topic of content.topics) expect(formatTopic(topic)).toBe(readFileSync(join(HELP_DIR, 'content/topics', `${topic.id}.md`), 'utf8'));
  });

  test('reports a topic that names a missing topic, tag or picture', () => {
    const broken = structuredClone(content.topics[0]!);
    broken.related = ['no-such-topic'];
    broken.tags = ['no-such-tag'];
    broken.blocks.push({ kind: 'media', items: [{ file: 'no-such.jpg', alt: '' }] });
    const byId = new Map(content.byId).set(broken.id, broken);
    const problems = checkContent({ ...content, byId }).join('\n');
    expect(problems).toContain('there is no topic "no-such-topic"');
    expect(problems).toContain('there is no tag "no-such-tag"');
    expect(problems).toContain('"no-such.jpg" is not in media.json');
    expect(problems).toContain('"no-such.jpg" has no description');
  });

  test('reports a link that goes nowhere', () => {
    const broken = structuredClone(content.topics[0]!);
    broken.know.push({ text: `See [a topic](no-such-topic.md), [this page](${broken.id}.md), [a site](http://example.com) and [a file](notes.txt).`, media: [] });
    const problems = checkContent({ ...content, byId: new Map(content.byId).set(broken.id, broken) }).join('\n');
    expect(problems).toContain('link: there is no topic "no-such-topic"');
    expect(problems).toContain('a topic cannot link to itself');
    expect(problems).toContain('This one does not: "http://example.com"');
    expect(problems).toContain('This one does not: "notes.txt"');
  });

  test('reports a need, a map, a button picture or a picture focus that cannot be drawn', () => {
    const broken = structuredClone(content.topics[0]!);
    const clip = Object.keys(content.media.files).find(name => name.endsWith('.mp4'))!;
    broken.needs = ['a-fast-phone'];
    broken.map = 'no-such-map';
    broken.know.push({ text: 'Tap the gear button {gear}.', media: [{ file: clip, alt: 'A clip.', focus: 'top' }] });
    const problems = checkContent({ ...content, byId: new Map(content.byId).set(broken.id, broken) }).join('\n');
    expect(problems).toContain('there is no "a-fast-phone" under "needs" in site.json');
    expect(problems).toContain('there is no map "no-such-map" in site.json');
    expect(problems).toContain('there is no button picture "{gear}" in site.json');
    expect(problems).toContain(`"${clip}#top" shows one end of a tall screenshot`);
  });

  describe('pictures side by side', () => {
    const [file] = Object.keys(content.media.files);
    const captioned = { file: file!, alt: 'One.', caption: 'Before.' };
    const bare = { file: file!, alt: 'Two.' };
    const problemsWith = (change: (topic: Topic) => void) => {
      const changed = structuredClone(content.topics[0]!);
      change(changed);
      return checkContent({ ...content, byId: new Map(content.byId).set(changed.id, changed) }).join('\n');
    };
    const missing = `pictures side by side each need a caption that says which picture is which, such as ![what it shows](file.jpg "Caption."). No caption: ${file}.`;

    test('each need a caption in a row of their own', () => {
      expect(problemsWith(topic => topic.blocks.push({ kind: 'media', items: [captioned, bare] }))).toContain(missing);
    });

    test('each need a caption under 1 step', () => {
      expect(problemsWith(topic => topic.blocks.push({ kind: 'steps', numbered: true, items: [{ text: 'Step.', media: [bare, captioned] }] }))).toContain(missing);
    });

    test('each need a caption under 1 note', () => {
      expect(problemsWith(topic => topic.know.push({ text: 'Note.', media: [captioned, bare] }))).toContain(missing);
    });

    test('a picture alone needs none, in a row, under a step or under a note', () => {
      const alone = problemsWith(topic => {
        topic.blocks.push({ kind: 'media', items: [bare] }, { kind: 'media', items: [bare] });
        topic.blocks.push({ kind: 'steps', numbered: true, items: [{ text: 'One.', media: [bare] }, { text: 'Two.', media: [bare] }] });
        topic.know.push({ text: 'Note.', media: [bare] }, { text: 'Another note.', media: [bare] });
      });
      expect(alone).not.toContain('side by side');
    });
  });
});

describe('the pages', () => {
  test('a topic page carries its own title, description and link', () => {
    const topic = content.byId.get('sign-in')!;
    const html = topicPage(site, topic);
    // The title ends with the words people search for. The top bar keeps the site's own name.
    expect(html).toContain(`<title>${topic.title} · Quran app for iPhone help</title>`);
    expect(html).toContain(`<meta property="og:title" content="${topic.title} · Quran app for iPhone help">`);
    expect(html).toContain(`<meta property="og:site_name" content="${content.site.name}">`);
    expect(html).toMatch(new RegExp(`<a class="brand" href="/help/"><img [^>]*>${content.site.name}</a>`));
    expect(html).toContain(`<link rel="canonical" href="${content.site.url}sign-in">`);
    expect(html).toContain('<meta property="og:image" content="https://ios.quran.app/help/assets/card.jpg">');
    expect(html).toContain('<meta name="twitter:card" content="summary_large_image">');
    expect(html.match(/<li class="step">/g)?.length).toBe(topic.blocks.flatMap(block => (block.kind === 'steps' ? block.items : [])).length);
  });

  describe('for search engines and browsers', () => {
    const html = topicPage(site, content.byId.get('sign-in')!);

    test('a topic says where it sits in the site', () => {
      const data = JSON.parse(/<script type="application\/ld\+json">(.*?)<\/script>/.exec(html)![1]!) as { itemListElement: { name: string; item?: string }[] };
      expect(data.itemListElement.map(entry => entry.name)).toEqual([content.site.name, 'Account and sync', content.byId.get('sign-in')!.title]);
      expect(data.itemListElement[0]!.item).toBe(content.site.url);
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

    test('every page names its icons, the app, and loads its font from the site itself', () => {
      for (const page of [html, homePage(site), notFoundPage(site)]) {
        expect(page).toContain('<link rel="icon" href="/favicon.ico" sizes="32x32">');
        expect(page).toContain('<link rel="apple-touch-icon" href="/help/assets/apple-touch-icon.png">');
        expect(page).toContain(`<meta name="apple-itunes-app" content="app-id=${content.site.appStoreId}">`);
        expect(page).toContain('href="/help/assets/fonts/readex-pro-latin.woff2"');
        expect(page).not.toContain('fonts.googleapis.com');
      }
    });

    test('every page names the app and who publishes it, with a link to each', () => {
      const line = '<span>For the <a class="ln" href="https://apps.apple.com/app/id1118663303" rel="noopener">Quran app</a> by <a class="ln" href="https://quran.com" rel="noopener">Quran.com</a> on iPhone and iPad, version 3.1.4 and later.</span>';
      for (const page of [html, homePage(site), notFoundPage(site)]) expect(page).toContain(line);
      expect(homePage(site)).toContain('<p>Short answers for the Quran app by Quran.com on iPhone and iPad, with the steps and pictures.</p>');
      expect(homePage(site)).toContain('<meta name="description" content="Short how-to answers for the Quran app by Quran.com on iPhone and iPad:');
    });

    test('a draft and the page for a missing address are kept out of search engines, and other pages are not', () => {
      const draft = { ...content.byId.get('sign-in')!, draft: true };
      const hidden = '<meta name="robots" content="noindex">';
      expect(topicPage(site, draft)).toContain(hidden);
      expect(notFoundPage(site)).toContain(hidden);
      expect(html).not.toContain(hidden);
      expect(homePage(site)).not.toContain(hidden);
      const map = siteMap([{ ...content, topics: [draft, content.byId.get('sign-out')!] }]);
      expect(map).toContain(`<loc>${content.site.url}</loc>`);
      expect(map).toContain(`<loc>${content.site.url}sign-out</loc>`);
      expect(map).not.toContain('sign-in');
    });

    test('at a temporary address every page is kept out of search engines', () => {
      const moved = { content: { ...content, url: 'https://quran-ios-help.example.workers.dev/help/', site: { ...content.site, url: 'https://quran-ios-help.example.workers.dev/help/', temporary: true } }, base: '/help/' };
      const page = topicPage(moved, content.byId.get('sign-in')!);
      expect(page).toContain('<meta name="robots" content="noindex">');
      expect(page).toContain('<link rel="canonical" href="https://quran-ios-help.example.workers.dev/help/sign-in">');
      expect(homePage(moved)).toContain('<meta name="robots" content="noindex">');
    });

    test('the home page has a title that says what the site is', () => {
      expect(homePage(site)).toContain(`<title>${content.site.strings.homeTitle}</title>`);
    });

    test('every page but the home page has a search field in its top bar', () => {
      const field = '<form class="find" id="find" role="search"';
      expect(topicPage(site, content.byId.get('sign-in')!)).toContain(field);
      expect(notFoundPage(site)).toContain(field);
      // The home page has its own large search box, and 2 fields would be 1 too many.
      expect(homePage(site)).not.toContain(field);
      expect(homePage(site)).toContain('<input id="q" type="search"');
    });

    test('every page has the list that search results go in, for the app\'s own search bar', () => {
      for (const page of [topicPage(site, content.byId.get('sign-in')!), homePage(site), notFoundPage(site)]) {
        expect(page).toContain('<div class="found" id="found" aria-live="polite"></div>');
      }
    });

    test('a page learns from its address that the app has a search bar, and keeps it for the visit', () => {
      // The script in the page's head, run here with stand-ins for what the browser gives it.
      const script = topicPage(site, content.byId.get('sign-in')!).match(/<script>(\(function\(\)\{.*?\}\)\(\))<\/script>/s)![1]!;
      const kept = new Map<string, string>();
      const open = (query: string) => {
        const dataset: Record<string, string> = {};
        const storage = { getItem: (key: string) => kept.get(key) ?? null, setItem: (key: string, value: string) => void kept.set(key, value) };
        new Function('document', 'location', 'sessionStorage', 'localStorage', script)(
          { documentElement: { dataset, classList: { add() {} } } },
          { search: query },
          storage,
          { getItem: () => null },
        );
        return dataset;
      };
      expect(open('').search).toBeUndefined();
      expect(open('?search=app&app=3.1.4').search).toBe('app');
      // The next page of the visit has no such address, and still knows.
      expect(open('').search).toBe('app');
      expect(open('').app).toBe('1');
      // Any other value says the app has no search bar after all.
      expect(open('?search=page').search).toBeUndefined();
    });
  });

  test('the built folder mirrors the addresses the host serves', async () => {
    const out = mkdtempSync(join(tmpdir(), 'help-build-'));
    const log = console.log;
    console.log = () => {};
    try {
      await build(out, undefined, true);
      // /help/ is a folder's page, and a topic is a page with no slash at the end.
      for (const file of ['help/index.html', 'help/sign-in.html', 'help/404.html', 'help/sitemap.xml', 'help/search.json', 'help/assets/styles.css', 'help/assets/app.js', 'help/assets/card.jpg', 'help/assets/fonts/readex-pro-latin.woff2']) {
        expect(`${file}: ${existsSync(join(out, file))}`).toBe(`${file}: true`);
      }
      // What belongs to the whole hostname sits beside the help folder.
      expect(readFileSync(join(out, 'robots.txt'), 'utf8')).toContain(`Sitemap: ${content.site.url}sitemap.xml`);
      expect(readFileSync(join(out, '_redirects'), 'utf8')).toBe('/ /help/ 302\n');
      expect(existsSync(join(out, 'favicon.ico'))).toBe(true);
      expect(existsSync(join(out, '404.html'))).toBe(true);
    } finally {
      console.log = log;
      rmSync(out, { recursive: true, force: true });
    }
  });

  describe('a warning', () => {
    const topic = structuredClone(content.byId.get('sign-in')!);
    topic.blocks = [{ kind: 'warning', text: 'Tapping **Zzyzx** cannot be undone.' }];
    topic.know = [
      { text: 'A note.', media: [] },
      { text: 'The qwfp list is deleted at once.', media: [], warning: true },
    ];
    const head = `<p class="warnhead"><svg[^>]* aria-hidden="true">.*?</svg>${content.site.strings.warning}</p>`;

    test('before Good to know is a box that starts with the word Warning', () => {
      expect(topicPage(site, topic)).toMatch(new RegExp(`<aside class="warn" role="note">${head}<p>Tapping <b>Zzyzx</b> cannot be undone\\.</p></aside>`));
    });

    test('under Good to know is a box in the list, in its place among the notes', () => {
      expect(topicPage(site, topic)).toMatch(new RegExp(`<ul role="list"><li>A note\\.</li><li class="warn">${head}<p>The qwfp list is deleted at once\\.</p></li></ul>`));
    });

    test('is part of the text that search and the label check read', () => {
      const text = topicText(topic);
      expect(text).toContain('Tapping **Zzyzx** cannot be undone.');
      expect(text).toContain('The qwfp list is deleted at once.');
      const withWarning = { ...content, topics: [topic] };
      expect(searchData({ content: withWarning, base: '/help/' }).docs[0]!.body).toContain('Tapping Zzyzx cannot be undone. A note. The qwfp list is deleted at once.');
    });
  });

  describe('a link in a sentence', () => {
    const text = 'If the card says something else, see [Something is **not** syncing](not-syncing.md) or [Quran.com](https://quran.com/?a=1&b=2).';

    test('goes to the topic or to the web page', () => {
      expect(inline(text, draw)).toBe(
        'If the card says something else, see <a class="ln" href="/help/not-syncing">Something is <b>not</b> syncing</a> or <a class="ln" href="https://quran.com/?a=1&amp;b=2" rel="noopener">Quran.com</a>.',
      );
    });

    test('is plain words in search, and in a row that is itself a link', () => {
      expect(plain(text)).toBe('If the card says something else, see Something is not syncing or Quran.com.');
      expect(inline(text, draw, false)).toBe('If the card says something else, see Something is <b>not</b> syncing or Quran.com.');
      const topic = structuredClone(content.byId.get('sign-in')!);
      topic.answer = text;
      const home = homePage({ content: { ...content, topics: [topic] }, base: '/help/' });
      // The footer has links of its own, so this looks at the page above it.
      expect(home.split('<footer>')[0]).not.toContain('class="ln"');
    });

    test('that is not a topic file or an https address stays as written', () => {
      expect(inline('[x](javascript:alert(1))', draw)).not.toContain('<a');
      expect(inline('[x](http://example.com)', draw)).not.toContain('<a');
    });
  });

  describe('a button picture in a sentence', () => {
    const text = 'Tap the ribbon button {ribbon} at the top, then the gear {gear}.';

    test('follows the words that name the button, and stays on their line', () => {
      expect(inline(text, draw)).toBe('Tap the ribbon <span class="nb">button&nbsp;<img class="bp" src="/help/img/btn-ribbon.png" width="26" height="26" alt=""></span> at the top, then the gear {gear}.');
      // Punctuation right after the picture stays with it, and a bold word before it is left whole.
      expect(inline('Tap (three sliders) {ribbon}.', draw)).toBe('Tap (three <span class="nb">sliders)&nbsp;<img class="bp" src="/help/img/btn-ribbon.png" width="26" height="26" alt="">.</span>');
      expect(inline('Tap **Edit** {ribbon} now.', draw)).toBe('Tap <b>Edit</b> <img class="bp" src="/help/img/btn-ribbon.png" width="26" height="26" alt=""> now.');
    });

    test('is left out of search and of the page description', () => {
      expect(plain(text)).toBe('Tap the ribbon button at the top, then the gear.');
    });
  });

  describe('what a topic needs', () => {
    const topic = structuredClone(content.byId.get('reading-bookmark')!);
    topic.needs = ['internet', 'account'];
    const html = topicPage(site, topic);

    test('is a line for each need, between the answer and the first step', () => {
      const line = html.indexOf('<ul class="needs" role="list">');
      expect(line).toBeGreaterThan(html.indexOf('class="lead"'));
      expect(line).toBeLessThan(html.indexOf('class="steps"'));
      for (const id of topic.needs) expect(html).toContain(`</svg>${content.site.needs[id]}</li>`);
      expect(topicPage(site, content.byId.get('reading-bookmark')!)).not.toContain('class="needs"');
    });

    test('is found by search', () => {
      expect(searchData({ content: { ...content, topics: [topic] }, base: '/help/' }).docs[0]!.body).toContain(content.site.needs.account!);
    });
  });

  describe('a screen map in a topic', () => {
    const map = content.site.maps[0]!;
    const topic = structuredClone(content.byId.get('sign-in')!);
    topic.map = map.id;
    const html = topicPage(site, topic);

    test('is drawn under the answer, and each number goes to its line in the list', () => {
      expect(html.indexOf('class="map inmap"')).toBeGreaterThan(html.indexOf('class="lead"'));
      map.spots.forEach((spot, n) => {
        expect(html).toContain(`<a class="spot" href="#map-${map.id}-${n + 1}"`);
        expect(html).toContain(`<li id="map-${map.id}-${n + 1}">`);
        if (spot.does) expect(html).toContain(`<p>${inline(spot.does, draw)}</p>`);
      });
    });

    test('does not link a spot back to the topic it is drawn in', () => {
      const own = structuredClone(content.byId.get(map.spots[0]!.topics[0]!)!);
      own.map = map.id;
      const list = topicPage(site, own).split('class="maplist"')[1]!.split('</ol>')[0]!;
      expect(list).not.toContain(`href="/help/${own.id}"`);
    });

    test('lends its words to search', () => {
      const body = searchData({ content: { ...content, topics: [topic] }, base: '/help/' }).docs[0]!.body;
      for (const spot of map.spots) expect(body).toContain(plain(spot.does ?? spot.label));
    });

    test('on the home page still opens each spot’s first topic', () => {
      expect(homePage(site)).toContain(`<a class="spot" href="/help/${map.spots[0]!.topics[0]}"`);
    });
  });

  describe('pictures', () => {
    const [file] = Object.keys(content.media.files).filter(name => name.endsWith('.jpg'));
    const shot = (caption: string) => ({ file: file!, alt: 'A screen.', caption });
    const topic = structuredClone(content.byId.get('sign-in')!);
    topic.know = [];
    topic.blocks = [
      { kind: 'media', items: [shot('One.')] },
      { kind: 'media', items: [shot('Before.'), shot('After.')] },
      { kind: 'media', items: [shot('One.'), shot('Two.'), shot('Three.')] },
      { kind: 'steps', numbered: true, items: [{ text: 'A step.', media: [shot('Before.'), shot('After.')] }] },
    ];
    const html = topicPage(site, topic);

    test('are a row to swipe on a phone, except 2 on lines of their own', () => {
      expect(html.match(/<div class="shots[^"]*">/g)).toEqual(['<div class="shots">', '<div class="shots pair">', '<div class="shots swipe">', '<div class="shots swipe">']);
    });

    test('with a focus show only the top or the bottom of the screenshot', () => {
      const focused = structuredClone(topic);
      focused.blocks = [{ kind: 'media', items: [{ ...shot('Top.'), focus: 'top' }, { ...shot('Bottom.'), focus: 'bottom' }] }];
      const page = topicPage(site, focused);
      expect(page).toContain('<img class="phone top"');
      expect(page).toContain('<img class="phone bottom"');
    });

    test('each open full size with a tap', () => {
      expect(html.match(new RegExp(`<a class="zoom" href="/help/img/${file}\\?v=[0-9a-f]{8}"><img class="phone`, 'g'))?.length).toBe(8);
    });

    test('a clip can be played and paused without the script', () => {
      const clips = content.topics.map(item => topicPage(site, item)).join('').match(/<video[^>]*>/g) ?? [];
      expect(clips.length).toBeGreaterThan(0);
      for (const clip of clips) expect(clip).toContain(' controls ');
    });
  });

  test('a table names each cell’s column, for the cards a phone draws', () => {
    const topic = structuredClone(content.byId.get('sign-in')!);
    topic.blocks = [
      { kind: 'table', head: ['Kind', '**How** many', 'Where'], rows: [['Highlight', 'No limit', 'The **Bookmarks** tab']] },
      { kind: 'table', head: ['In 3.0', 'In 3.1'], rows: [['A', 'B']] },
    ];
    const html = topicPage(site, topic);
    expect(html).toContain('<div class="table cards">');
    expect(html).toContain('<tr><th scope="row">Highlight</th><td data-label="How many">No limit</td><td data-label="Where">The <b>Bookmarks</b> tab</td></tr>');
    expect(html).toContain('<div class="table"><table>');
  });

  test('steps and notes are read out as lists', () => {
    const html = topicPage(site, content.byId.get('reading-bookmark')!);
    expect(html).toContain('<ol class="steps" role="list">');
    expect(html).toContain('<ul role="list">');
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

  test('the page for an address that does not exist offers search, all topics and the most asked topics', () => {
    const html = notFoundPage(site);
    expect(html).toContain('href="/help/?find=1" data-find');
    expect(html).toContain('<a class="btn ghost" href="/help/">');
    for (const id of content.site.popular) expect(html).toContain(`<a class="row slim" href="/help/${id}">`);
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

  test('every picture is sized, so the page does not jump while it loads', () => {
    for (const topic of content.topics) {
      const html = topicPage(site, topic);
      const pictures = html.match(/<(img class="phone|video)[^>]*>/g) ?? [];
      // A topic that draws a screen map has that map's picture too.
      expect(pictures.length).toBe(topicMedia(topic).length + (topic.map ? 1 : 0));
      for (const picture of pictures) expect(picture).toMatch(/ width="\d+" height="\d+"/);
    }
  });

  test('the home page links every topic', () => {
    const html = homePage(site);
    for (const topic of content.topics) expect(html).toContain(`href="/help/${topic.id}"`);
  });

  test('the search data has every topic, and the most asked ones for a search that finds nothing', () => {
    const data = searchData(site);
    expect(data.docs.map(doc => doc.id)).toEqual(content.topics.map(topic => topic.id));
    expect(data.popular).toEqual(content.site.popular);
    expect(data.strings.write).toBeTruthy();
  });

  test('each app icon but the default one gets its colors', () => {
    const css = themeCss(content.themes);
    for (const theme of content.themes) expect(css.includes(`[data-icon="${theme.id}"]`)).toBe(!theme.default);
  });
});

describe('a translation', () => {
  /** English content dressed as another language: the same topics, so every difference a test makes is its own. */
  const pretend = (change: (topics: Map<string, Topic>) => void): Content => {
    const byId = new Map([...content.byId].map(([id, topic]) => [id, structuredClone(topic)]));
    change(byId);
    return { ...content, lang: { code: 'xx', name: 'Pretend', dir: 'rtl' }, url: `${content.site.url}xx/`, byId, topics: content.topics.map(topic => byId.get(topic.id)!).filter(Boolean) };
  };
  const problems = (change: (topics: Map<string, Topic>) => void) => checkTranslation(content, pretend(change)).filter(problem => problem.includes('/topics/'));

  test('that keeps everything but the words has no problems', () => {
    expect(
      problems(topics => {
        const topic = topics.get('sign-in')!;
        topic.title = 'Other words';
        topic.answer = topic.answer.replace(/[a-z]+ /, 'word ');
        topic.keywords = ['other'];
      }),
    ).toEqual([]);
  });

  test('is told about a step that was dropped, a picture that was changed and a link that was lost', () => {
    const found = problems(topics => {
      const steps = topics.get('reading-bookmark')!.blocks.find(block => block.kind === 'steps') as Extract<Topic['blocks'][number], { kind: 'steps' }>;
      steps.items.pop();
      steps.items[1]!.media[0]!.file = 'other.jpg';
      const note = topics.get('new-phone')!.blocks.flatMap(block => (block.kind === 'steps' ? block.items : [])).find(step => step.text.includes('(not-syncing.md)'))!;
      note.text = note.text.replace(/\[(.+?)\]\(not-syncing\.md\)/, '$1');
      topics.delete('sign-out');
      topics.get('notes')!.tags = ['basics'];
    }).join('\n');
    expect(found).toContain('xx/topics/reading-bookmark.md: block 1, the number of items differs from English. English: 4. Here: 3.');
    expect(found).toContain('pictures differs from English');
    expect(found).toContain('xx/topics/new-phone.md');
    expect(found).toContain('links and button pictures differs from English');
    expect(found).toContain('xx/topics/sign-out.md is missing');
    expect(found).toContain('xx/topics/notes.md: the tags differs from English');
  });

  test('shows a picture retaken in its language when the media list has one, and the English one otherwise', () => {
    const [file] = Object.keys(content.media.files);
    const other = pretend(() => {});
    expect(localFile(other, file!)).toBe(file!);
    const retaken = { ...other, media: { ...other.media, files: { ...other.media.files, [`xx-${file}`]: other.media.files[file!]! } } };
    expect(localFile(retaken, file!)).toBe(`xx-${file}`);
    expect(localFile({ ...retaken, lang: content.lang }, file!)).toBe(file!);
  });

  test('has pages in its own language and direction that point to the same page in English', () => {
    const other = pretend(() => {});
    const shown = [
      { code: 'en', name: 'English', url: content.url, base: '/help/' },
      { code: 'xx', name: 'Pretend', url: other.url, base: '/help/xx/' },
    ];
    const html = topicPage({ content: other, base: '/help/xx/', root: '/help/', languages: shown }, other.byId.get('sign-in')!);
    expect(html).toContain('<html lang="xx" dir="rtl">');
    expect(html).toContain(`<link rel="canonical" href="${content.site.url}xx/sign-in">`);
    expect(html).toContain(`<link rel="alternate" hreflang="en" href="${content.site.url}sign-in">`);
    expect(html).toContain(`<link rel="alternate" hreflang="xx" href="${content.site.url}xx/sign-in">`);
    expect(html).toContain('<a class="lang" href="/help/sign-in" lang="en" hreflang="en">English</a>');
    // Links between topics stay in the language; pictures and styles are shared.
    expect(html).toContain('href="/help/xx/new-phone"');
    expect(html).toContain('<link rel="stylesheet" href="/help/assets/styles.css">');
    expect(html).toMatch(/<img class="phone[^"]*" src="\/help\/img\//);
  });

  for (const code of languages().slice(1)) {
    const translated = loadContent(HELP_DIR, code);

    test(`${code}: has nothing wrong with it and still matches English`, () => {
      expect(checkContent(translated)).toEqual([]);
      expect(checkTranslation(content, translated)).toEqual([]);
    });

    test(`${code}: names the app and who publishes it in its own words`, () => {
      const html = topicPage({ content: translated, base: `/help/${code}/`, root: '/help/' }, translated.byId.get('sign-in')!);
      const own = translated.words!.strings!;
      expect(html).toContain(`<title>${translated.byId.get('sign-in')!.title} · ${own.titleSuffix}</title>`);
      const footer = html.split('<footer>')[1]!;
      expect(footer).toContain('href="https://apps.apple.com/app/id1118663303"');
      expect(footer).toContain('<a class="ln" href="https://quran.com" rel="noopener">Quran.com</a>');
      expect(own.footer).not.toBe(content.site.strings.footer);
      expect(homePage({ content: translated, base: `/help/${code}/`, root: '/help/' })).toContain(`<p>${own.intro}</p>`);
      expect(own.intro).toContain('Quran.com');
    });

    test(`${code}: is written in the one form the tools write`, () => {
      const heading = translated.site.strings.know;
      for (const topic of translated.topics) expect(formatTopic(topic, heading)).toBe(readFileSync(join(HELP_DIR, 'content', code, 'topics', `${topic.id}.md`), 'utf8'));
    });
  }
});
