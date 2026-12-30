// Turns the content into HTML pages. Every page is complete without JavaScript; the browser script adds search,
// the tag filter, the map tabs, the share button, a full-size view of a picture, the clips' play button and the
// app icon's colors.

import { BASE_LANGUAGE, isClip, localFile, servedFile, stillOf, topicWords, type Content } from './content.ts';
import { escapeHtml, inline, plain, type Draw } from './inline.ts';
import type { SearchDoc } from './search.ts';
import type { Block, Media, ScreenMap, Theme, Topic } from './types.ts';

export interface Build {
  content: Content;
  /** The path this content's pages are served under, starting and ending with a slash: /help/, or /help/ar/. */
  base: string;
  /** The path of the files every language shares (pictures, styles, the script), such as /help/. Without it, `base`. */
  root?: string;
  /** Every language the site is built in, with the address of its home page, for the links between languages. */
  languages?: { code: string; name: string; url: string; base: string }[];
  /** The address of each font file after assets/fonts/, by its name: the name, then ?v= and the start of its checksum. */
  fonts?: Record<string, string>;
}

/** The path of the shared files. */
const rootOf = (site: Build) => site.root ?? site.base;

/** A number as the language writes it: 3, or ٣ in Arabic, which is what the app shows on its own screens. */
export const digits = (lang: Content['lang'], value: number) => (lang.code === 'ar' ? new Intl.NumberFormat('ar-u-nu-arab', { useGrouping: false }).format(value) : String(value));

/**
 * A day as the page's language writes it: 29 December 2026, or ٢٩ ديسمبر ٢٠٢٦. `date` is a date as git writes it, and
 * the day is the one on the calendar where the change was made, whatever the time zone of the machine that builds.
 * Only the month's name comes from the language's own data; the order and the digits are set here, so every
 * machine writes the same line.
 */
export function dayText(lang: Content['lang'], date: string): string {
  const [year, month, day] = date.slice(0, 10).split('-').map(Number) as [number, number, number];
  const locale = lang.code === 'ar' ? 'ar-u-ca-gregory' : lang.code === 'en' ? 'en-GB' : lang.code;
  const name = new Intl.DateTimeFormat(locale, { month: 'long', timeZone: 'UTC' }).format(new Date(Date.UTC(year, month - 1, day)));
  return `${digits(lang, day)} ${name} ${digits(lang, year)}`;
}

// A button picture can have its own file in a language, as any picture can: the back arrow points the other way in Arabic.
const draw = (site: Build): Draw => ({
  base: site.base,
  root: rootOf(site),
  buttons: Object.fromEntries(Object.entries(site.content.site.buttons).map(([name, file]) => [name, servedFile(site.content, localFile(site.content, file))])),
});
/** A sentence of a topic as HTML. */
const rich = (site: Build, text: string) => inline(text, draw(site));
/** The app's page in the App Store, in the reader's own country. */
export const appStoreUrl = (site: Content['site']) => `https://apps.apple.com/app/id${site.appStoreId}`;
/**
 * A block of page data: JSON that tells a search engine what the page is, in schema.org's words. The characters
 * that mean something to the HTML around it are written as escapes, so no title or sentence can end the script
 * element, start a comment or be read as markup. JSON reads an escape as the character itself.
 */
const pageData = (data: Record<string, unknown>) =>
  `<script type="application/ld+json">${JSON.stringify({ '@context': 'https://schema.org', ...data }).replace(/[<>&\u2028\u2029]/g, char => `\\u${char.charCodeAt(0).toString(16).padStart(4, '0')}`)}</script>`;
/** Who publishes the app and these pages, for the page data. */
const publisherData = ({ publisher }: Content['site']) => ({ '@type': 'Organization', name: publisher.name, url: publisher.url });
/** A sentence drawn inside a link, such as a row in a list: its own links stay plain words. */
const flat = (site: Build, text: string) => inline(text, draw(site), false);

const CLOSE_ICON = '<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg>';
const SEARCH_ICON = (size: number) =>
  `<svg width="${size}" height="${size}" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="8.5" cy="8.5" r="6"/><path d="m13 13 5 5" stroke-linecap="round"/></svg>`;

/**
 * Runs before the page is drawn, so the app icon's colors and a chosen light or dark look show without a flash.
 * ?icon=<id> and ?theme=light|dark|auto come from the app and last for the visit. The switch in the footer is
 * remembered on the device. ?app=<version and device> says the page is shown inside the app, which has its own
 * bar, share button and appearance setting, so the page hides its own. ?search=app says the app has a search bar
 * too: the page hides its search fields, and the app passes what is typed to window.helpSearch.
 */
const THEME_SCRIPT = `(function(){var d=document.documentElement;try{var q=new URLSearchParams(location.search),p=q.get('icon');if(p)sessionStorage.setItem('help-icon',p);var i=p||sessionStorage.getItem('help-icon');if(i)d.dataset.icon=i;var t=q.get('theme');if(t)sessionStorage.setItem('help-theme',t);t=t||sessionStorage.getItem('help-theme')||localStorage.getItem('help-theme');if(t==='light'||t==='dark')d.dataset.theme=t;var a=q.get('app');if(a)sessionStorage.setItem('help-app',a);if(a||sessionStorage.getItem('help-app'))d.dataset.app='1';var f=q.get('search');if(f)sessionStorage.setItem('help-search',f);if((f||sessionStorage.getItem('help-search'))==='app')d.dataset.search='app'}catch(e){}d.classList.add('js')})()`;

/**
 * Runs right after the footer, before it is drawn. Inside the app the footer's line is plain words: a link there
 * would open a sheet over the app, and the one on the app's name would show the App Store page of the app the
 * reader is already in. Each link is replaced by its words, so a screen reader finds no link either.
 */
const FOOTER_SCRIPT = `(function(){if(!('app' in document.documentElement.dataset))return;var l=document.querySelectorAll('footer a.ln');for(var i=0;i<l.length;i++)l[i].replaceWith(l[i].textContent)})()`;

const ICON = (paths: string, cls = '') => `<svg${cls ? ` class="${cls}"` : ''} width="18" height="18" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths}</svg>`;
const LINK_ICON = ICON('<path d="M8.5 11.5a3.5 3.5 0 0 0 5 0l3-3a3.5 3.5 0 0 0-5-5l-1 1"/><path d="M11.5 8.5a3.5 3.5 0 0 0-5 0l-3 3a3.5 3.5 0 0 0 5 5l1-1"/>', 'i-link');
const SHARE_ICON = ICON('<path d="M10 12.5V2.5M6.5 5.5 10 2l3.5 3.5"/><path d="M6 9H4.5v8.5h11V9H14"/>', 'i-share');
const DONE_ICON = ICON('<path d="m4 10.5 4 4 8-9"/>', 'i-done');

/**
 * A picture or a clip. A picture is a link to itself, so a tap shows it full size; the script shows it over the
 * page. A clip carries the browser's own controls for readers without the script, which swaps them for a button.
 */
function figure(site: Build, media: Media): string {
  const { content } = site;
  const root = rootOf(site);
  // The language's own picture when it has one, else the English one.
  const name = localFile(content, media.file);
  const clip = isClip(name);
  const file = content.media.files[clip ? stillOf(name) : name];
  const size = file ? ` width="${file.w}" height="${file.h}"` : '';
  const wide = !!file && file.w > file.h * 1.25;
  // With a focus, the frame is short and shows only the top or the bottom of the screenshot.
  const cls = `phone${wide ? ' wide' : ''}${media.focus ? ` ${media.focus}` : ''}`;
  const alt = escapeHtml(media.alt);
  const src = `${root}img/${servedFile(content, name)}`;
  const tag = clip
    ? `<div class="clip"><video class="${cls}" src="${src}" poster="${root}img/${servedFile(content, stillOf(name))}"${size} muted loop playsinline controls preload="metadata" aria-label="${alt}"></video></div>`
    : `<a class="zoom" href="${src}"><img class="${cls}" src="${src}"${size} loading="lazy" alt="${alt}"></a>`;
  return `<figure${wide ? ' class="w"' : ''}>${tag}${media.caption ? `<figcaption>${rich(site, media.caption)}</figcaption>` : ''}</figure>`;
}

/**
 * A group of pictures. On a wide screen they sit side by side. On a phone a group is one row that the reader
 * swipes, except 2 pictures on lines of their own, which stay side by side at half the width each.
 */
function shots(site: Build, media: Media[], own = false): string {
  if (!media.length) return '';
  const kind = media.length < 2 ? '' : own && media.length === 2 ? ' pair' : ' swipe';
  return `<div class="shots${kind}">${media.map(item => figure(site, item)).join('')}</div>`;
}

const tagTitles = (content: Content) => Object.fromEntries(content.site.tags.map(tag => [tag.id, tag.title]));

function tagsHtml({ content, base }: Build, topic: Topic, links: boolean): string {
  const titles = tagTitles(content);
  return `<span class="tags">${topic.tags.map(tag => (links ? `<a class="tag" href="${base}?tag=${tag}">${escapeHtml(titles[tag]!)}</a>` : `<span class="tag">${escapeHtml(titles[tag]!)}</span>`)).join('')}</span>`;
}

function row(site: Build, topic: Topic): string {
  return `<a class="row" href="${site.base}${topic.id}"><h3>${escapeHtml(topic.title)}</h3><p>${flat(site, topic.answer)}</p>${tagsHtml(site, topic, false)}<span class="go sep" aria-hidden="true">›</span></a>`;
}

/** A row for the end of a page: the title and the first line of the answer. */
function slimRow(site: Build, topic: Topic): string {
  return `<a class="row slim" href="${site.base}${topic.id}"><h3>${escapeHtml(topic.title)}</h3><p>${flat(site, topic.answer)}</p><span class="go sep" aria-hidden="true">›</span></a>`;
}

const WARNING_ICON = '<svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true"><path fill="currentColor" fill-rule="evenodd" d="M8 1.2 15.4 14H.6L8 1.2Zm-.8 5.1v3.9h1.6V6.3H7.2Zm0 4.9v1.6h1.6v-1.6H7.2Z"/></svg>';

/** The inside of a warning box: the word Warning, then the sentence. */
const warning = (site: Build, text: string) => `<p class="warnhead">${WARNING_ICON}${escapeHtml(site.content.site.strings.warning!)}</p><p>${rich(site, text)}</p>`;

function block(site: Build, item: Block, next: Block | undefined): string {
  if (item.kind === 'warning') return `<aside class="warn" role="note">${warning(site, item.text)}</aside>`;
  if (item.kind === 'text') return `<p class="${next?.kind === 'steps' ? 'ways' : 'intro'}">${rich(site, item.text)}</p>`;
  if (item.kind === 'media') return shots(site, item.items, true);
  if (item.kind === 'table') {
    // On a phone a table of 3 columns or more is drawn as 1 card per row, and each cell then shows its column's
    // heading as a small label.
    const head = item.head.map(cell => `<th scope="col">${rich(site, cell)}</th>`).join('');
    const rows = item.rows
      .map(cells => `<tr>${cells.map((cell, index) => (index ? `<td data-label="${escapeHtml(plain(item.head[index]!))}">${rich(site, cell)}</td>` : `<th scope="row">${rich(site, cell)}</th>`)).join('')}</tr>`)
      .join('');
    return `<div class="table${item.head.length > 2 ? ' cards' : ''}"><table><thead><tr>${head}</tr></thead><tbody>${rows}</tbody></table></div>`;
  }
  // role="list": Safari stops reading a list as a list once its markers are removed in CSS.
  const steps = item.items.map((step, index) => `<li class="step"><span class="n" aria-hidden="true">${item.numbered ? digits(site.content.lang, index + 1) : ''}</span><p>${rich(site, step.text)}</p>${shots(site, step.media)}</li>`).join('');
  return item.numbered ? `<ol class="steps" role="list">${steps}</ol>` : `<ul class="steps plain" role="list">${steps}</ul>`;
}

interface Page {
  title: string;
  description: string;
  /** The path after the base, such as "sign-in", or "" for the home page. */
  path: string;
  body: string;
  article?: boolean;
  /** Keeps the page out of search engines: a page that is not an answer yet, or not a page at all. */
  unlisted?: boolean;
  /** The page is shown at any address that has no page, so it has no address of its own to name. */
  missing?: boolean;
  /** More lines for the head, such as the page's place in the site for search engines. */
  head?: string;
  /** The page has a search box of its own, so its top bar has none: the home page. */
  ownSearch?: boolean;
}

/** The page color in light and in dark, for the browser's own bars. They match --bg in styles.css. */
const BAR_COLORS = { light: '#fafafa', dark: '#000000' };

function page(build: Build, { title, description, path, body, article, unlisted, missing, head, ownSearch }: Page): string {
  const { content, base } = build;
  const root = rootOf(build);
  const { site, themes, lang } = content;
  const s = site.strings;
  const url = content.url + path;
  // The same page in each language, for search engines and for the link in the footer that switches language.
  const others = (build.languages ?? []).filter(other => other.code !== lang.code);
  const alternates = others.length && !missing
    ? [...(build.languages ?? []), { code: 'x-default', url: build.languages![0]!.url }].map(other => `<link rel="alternate" hreflang="${other.code}" href="${other.url}${path}">`)
    : [];
  const switches = others.map(other => `<a class="lang" href="${other.base}${path}" lang="${other.code}" hreflang="${other.code}">${escapeHtml(other.name)}</a>`).join('');
  const standard = themes.find(theme => theme.default)!;
  const icons = escapeHtml(JSON.stringify(Object.fromEntries(themes.map(theme => [theme.id, servedFile(content, theme.icon)]))));
  const font = `readex-pro-${lang.code === 'ar' ? 'arabic' : 'latin'}.woff2`;
  // The words the browser script shows or reads out.
  const words = escapeHtml(JSON.stringify(Object.fromEntries(['share', 'copied', 'copyFail', 'close', 'play', 'pause', 'seek'].map(key => [key, s[key]!]))));
  const meta = [
    `<meta name="description" content="${escapeHtml(description)}">`,
    missing ? '' : `<link rel="canonical" href="${url}">`,
    ...alternates,
    `<meta property="og:type" content="${article ? 'article' : 'website'}">`,
    `<meta property="og:site_name" content="${escapeHtml(site.name)}">`,
    `<meta property="og:title" content="${escapeHtml(title)}">`,
    `<meta property="og:description" content="${escapeHtml(description)}">`,
    missing ? '' : `<meta property="og:url" content="${url}">`,
    // One picture for every shared link: the app icon and the site's name. The title and description above
    // say what the page is.
    `<meta property="og:image" content="${site.url}assets/card.jpg">`,
    `<meta property="og:image:width" content="1200">`,
    `<meta property="og:image:height" content="630">`,
    `<meta property="og:image:alt" content="${escapeHtml(s.cardAlt!)}">`,
    `<meta property="og:locale" content="${lang.code === 'ar' ? 'ar_AR' : 'en_US'}">`,
    `<meta name="twitter:card" content="summary_large_image">`,
    unlisted || site.temporary ? `<meta name="robots" content="noindex">` : '',
    // Safari on an iPhone offers the app in a bar at the top of the page.
    `<meta name="apple-itunes-app" content="app-id=${escapeHtml(site.appStoreId)}">`,
    `<meta name="theme-color" content="${BAR_COLORS.light}" media="(prefers-color-scheme: light)">`,
    `<meta name="theme-color" content="${BAR_COLORS.dark}" media="(prefers-color-scheme: dark)">`,
    `<link rel="icon" href="/favicon.ico" sizes="32x32">`,
    // The app icon with round corners, as it looks on a phone. The larger one is for sharp screens.
    `<link rel="icon" type="image/png" sizes="32x32" href="${root}assets/favicon-32.png">`,
    `<link rel="icon" type="image/png" sizes="96x96" href="${root}assets/favicon-96.png">`,
    `<link rel="apple-touch-icon" href="${root}assets/apple-touch-icon.png">`,
    head ?? '',
  ];
  return `<!DOCTYPE html>
<html lang="${lang.code}" dir="${lang.dir}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${escapeHtml(title)}</title>
${meta.filter(Boolean).join('\n')}
<link rel="preload" as="font" type="font/woff2" crossorigin href="${root}assets/fonts/${build.fonts?.[font] ?? font}">
<link rel="stylesheet" href="${root}assets/styles.css">
<script>${THEME_SCRIPT}</script>
<script type="module" src="${root}assets/app.js"></script>
</head><body data-base="${base}" data-root="${root}" data-bar-light="${BAR_COLORS.light}" data-bar-dark="${BAR_COLORS.dark}" data-contact="${escapeHtml(site.contact.form)}" data-contact-field="${escapeHtml(site.contact.appField)}" data-words="${words}">

<header class="top"><div class="wrap">
  <a class="brand" href="${base}"><img id="appIcon" src="${root}img/${servedFile(content, standard.icon)}" width="28" height="28" alt="" data-icons="${icons}">${escapeHtml(site.name)}</a>
  ${
    ownSearch
      ? ''
      : `<form class="find" id="find" role="search" action="${base}">
    <label class="findbox">${SEARCH_ICON(16)}<input id="fq" name="q" type="search" autocomplete="off" enterkeyhint="search" placeholder="${escapeHtml(s.search!)}" data-short="${escapeHtml(s.search!)}" data-long="${escapeHtml(s.searchHelp!)}" aria-label="${escapeHtml(s.searchHelp!)}" aria-controls="found"></label>
    <button class="findclose" id="findclose" type="button" aria-label="${escapeHtml(s.close!)}" hidden>${CLOSE_ICON}</button>
  </form>`
  }
  <div class="found" id="found" aria-live="polite"></div>
</div></header>

${body}

<footer><div class="wrap">
  <span>${rich(build, s.footer!.replace('{appStore}', appStoreUrl(site)).replace('{publisher}', site.publisher.url))}</span>
  ${switches ? `<nav class="langs" aria-label="${escapeHtml(s.language!)}">${switches}</nav>` : ''}
  <div class="looks" role="group" aria-labelledby="looksLabel"><span id="looksLabel">${escapeHtml(s.appearance!)}</span><div>${(['auto', 'light', 'dark'] as const).map(look => `<button type="button" data-look="${look}" aria-pressed="${look === 'auto'}">${escapeHtml(s[`look-${look}`]!)}</button>`).join('')}</div></div>
</div></footer>
<script>${FOOTER_SCRIPT}</script>
</body></html>
`;
}

/**
 * "If this page did not solve the problem", with a link straight to the Contact Us form. In a browser a second
 * sentence says where the form is in the app. Inside the app the page shows another one in its place, which says
 * what the form already knows. That one is true only inside the app, so it is not in the page's text, where a
 * search engine would read it: it waits in an attribute, and the stylesheet draws it when the page is in the app.
 */
const stuck = (site: Build) => {
  const { strings, contact } = site.content.site;
  return `<p class="stuck" data-inapp="${escapeHtml(strings.stuckApp!)}">${rich(site, strings.stuck!.replace('{contact}', contact.form))} <span class="inweb">${rich(site, strings.stuckWeb!)}</span></p>`;
};

const NEED_ICONS: Record<string, string> = {
  internet: ICON('<path d="M2.5 8a11 11 0 0 1 15 0M5 11a7.2 7.2 0 0 1 10 0M7.6 13.8a3.6 3.6 0 0 1 4.8 0"/><circle cx="10" cy="16.3" r=".6" fill="currentColor"/>'),
  download: ICON('<path d="M10 3v9.5M6.2 9 10 12.8 13.8 9M4 16.5h12"/>'),
  account: ICON('<circle cx="10" cy="6.8" r="3.2"/><path d="M3.8 17a6.3 6.3 0 0 1 12.4 0"/>'),
};
const DOT_ICON = ICON('<circle cx="10" cy="10" r="2" fill="currentColor"/>');

/** What the reader needs before step 1, from the topic's "needs" header: a quiet line for each. */
function needs({ content }: Build, topic: Topic): string {
  if (!topic.needs.length) return '';
  return `<ul class="needs" role="list">${topic.needs.map(id => `<li>${NEED_ICONS[id] ?? DOT_ICON}${escapeHtml(content.site.needs[id]!)}</li>`).join('')}</ul>`;
}

/**
 * A screenshot with numbered spots and the list that says what each one is. The home page links each spot to
 * its first topic. Inside a topic a spot goes to its line in the list, and each line says what the control does.
 */
function mapPanel(site: Build, map: ScreenMap, inTopic?: Topic): string {
  const { content, base } = site;
  const image = localFile(content, map.image);
  const file = content.media.files[image];
  const at = (n: number) => `map-${map.id}-${n + 1}`;
  const links = (ids: string[]) => ids.filter(id => id !== inTopic?.id).map(id => `<a href="${base}${id}">${escapeHtml(content.byId.get(id)!.title)}</a>`).join('');
  const spots = map.spots
    .map((spot, n) => `<a class="spot" href="${inTopic ? `#${at(n)}` : `${base}${spot.topics[0]}`}" style="left:${((spot.x / (file?.w ?? 1)) * 100).toFixed(2)}%;top:${((spot.y / (file?.h ?? 1)) * 100).toFixed(2)}%" aria-label="${escapeHtml(spot.label)}">${digits(content.lang, n + 1)}</a>`)
    .join('');
  const list = map.spots
    .map((spot, n) => `<li${inTopic ? ` id="${at(n)}"` : ''}><span class="n" aria-hidden="true">${digits(content.lang, n + 1)}</span><div><b class="spotname">${escapeHtml(spot.label)}</b>${inTopic && spot.does ? `<p>${rich(site, spot.does)}</p>` : ''}${links(spot.topics)}</div></li>`)
    .join('');
  return `<div class="mapfig"><img class="phone" src="${rootOf(site)}img/${servedFile(content, image)}" width="${file?.w}" height="${file?.h}" loading="lazy" alt="${escapeHtml(map.alt)}">${spots}</div><ol class="maplist" role="list">${list}</ol>`;
}

export function topicPage(site: Build, topic: Topic): string {
  const { content, base } = site;
  const s = content.site.strings;
  const section = content.site.sections.find(item => item.id === content.sectionOf.get(topic.id))!;
  // Where the page sits in the site, for search engines: Help, then its section, then the topic.
  const trail = [
    { name: content.site.name, item: content.url },
    { name: section.title, item: `${content.url}#sec-${section.id}` },
    { name: topic.title },
  ].map((entry, index) => ({ '@type': 'ListItem', position: index + 1, ...entry }));
  const crumbs = pageData({ '@type': 'BreadcrumbList', itemListElement: trail });
  const related = topic.related.map(id => content.byId.get(id)!);
  // When the topic's own file last changed. A quiet line, for a reader who wonders whether the steps are current.
  const changed = content.updated?.get(topic.id);
  // What the page is, for search engines and answer engines: an article about this app, from this publisher.
  // "about" is a plain Thing. Typed as a software app, Google would expect a price and a rating that a help page
  // does not have.
  const article = pageData({
    '@type': 'Article',
    headline: topic.title,
    description: plain(topic.answer),
    ...(changed ? { dateModified: changed } : {}),
    inLanguage: content.lang.code,
    mainEntityOfPage: { '@type': 'WebPage', '@id': content.url + topic.id },
    author: publisherData(content.site),
    publisher: publisherData(content.site),
    about: { '@type': 'Thing', name: content.site.appName, url: appStoreUrl(content.site) },
  });
  const updated = changed ? `<p class="updated">${escapeHtml(s.updated!).replace('{date}', `<time datetime="${changed.slice(0, 10)}">${dayText(content.lang, changed)}</time>`)}</p>` : '';
  const map = content.site.maps.find(item => item.id === topic.map);
  const note = (item: Topic['know'][number]) => (item.warning ? `<li class="warn">${warning(site, item.text)}</li>` : `<li>${rich(site, item.text)}${shots(site, item.media)}</li>`);
  // The share button needs the script, so it shows once the script has run. On a phone it opens the share sheet.
  const share = `<button class="sharebtn" type="button" id="copy">${LINK_ICON}${SHARE_ICON}${DONE_ICON}<span>${escapeHtml(s.copy!)}</span></button>`;
  // The article is the topic alone. What follows it is in an aside: other topics' answers, the tags and the line
  // about writing to us are not part of this topic's answer, and a search engine should not quote them as such.
  const body = `<main><div class="wrap"><article class="topic">
  <div class="crumbrow"><p class="crumb"><a href="${base}">${escapeHtml(content.site.name)}</a> <span class="sep" aria-hidden="true">›</span> <a href="${base}#sec-${section.id}">${escapeHtml(section.title)}</a> <span class="chip">${escapeHtml(content.site.typeLabels[topic.type])}</span></p>${share}</div>
  <h1>${escapeHtml(topic.title)}</h1>
  <p class="lead">${rich(site, topic.answer)}</p>
  ${needs(site, topic)}
  ${topic.draft ? `<p class="draft">${escapeHtml(s.draft!)}</p>` : ''}
  ${map ? `<div class="map inmap">${mapPanel(site, map, topic)}</div>` : ''}
  ${topic.blocks.map((item, index) => block(site, item, topic.blocks[index + 1])).join('\n  ')}
  ${topic.know.length ? `<section class="know"><h2>${escapeHtml(s.know!)}</h2><ul role="list">${topic.know.map(note).join('')}</ul></section>` : ''}
  ${updated}
</article>
<aside class="more">
  ${related.length ? `<section class="rel"><h2>${escapeHtml(s.related!)}</h2><div class="list">${related.map(other => slimRow(site, other)).join('')}</div></section>` : ''}
  ${tagsHtml(site, topic, true)}
  ${stuck(site)}
</aside></div></main>`;
  return page(site, {
    // People search for "iPhone", not "iOS", so a topic's title ends with words of its own, not with the site's name.
    title: `${topic.title} · ${s.titleSuffix}`,
    description: plain(topic.answer),
    path: topic.id,
    body,
    article: true,
    // A draft has not been checked in the app, so it is not offered to search engines yet.
    unlisted: topic.draft,
    head: `${crumbs}\n${article}`,
  });
}

function mapsHtml(site: Build): string {
  const { content } = site;
  const s = content.site.strings;
  const maps = content.site.maps;
  if (!maps.length) return '';
  const panel = (map: ScreenMap, index: number) => `<div class="map mappanel${index ? '' : ' on'}" data-panel="${index}">${mapPanel(site, map)}</div>`;
  const tabs = maps.map((map, index) => `<button type="button" role="tab" aria-selected="${index === 0}" data-map="${index}">${escapeHtml(map.title)}</button>`).join('');
  return `<section class="sec" id="sec-maps"><h2>${escapeHtml(s.maps!)}</h2><p>${escapeHtml(s.mapsHint!)}</p><div class="maptabs" role="tablist">${tabs}</div>${maps.map(panel).join('')}</section>`;
}

export function homePage(site: Build): string {
  const { content, base } = site;
  const s = content.site.strings;
  const inSection = (id: string) => content.topics.filter(topic => content.sectionOf.get(topic.id) === id);
  const rail = content.site.sections.map(section => `<a href="#sec-${section.id}">${escapeHtml(section.title)}<span>${digits(content.lang, inSection(section.id).length)}</span></a>`).join('');
  const browse = content.site.tags
    .filter(tag => content.topics.some(topic => topic.tags.includes(tag.id)))
    .map(tag => `<a href="${base}?tag=${tag.id}" data-tag="${tag.id}" aria-current="false">${escapeHtml(tag.title)}</a>`)
    .join('');
  const picks = content.site.popular
    .map(id => content.byId.get(id)!)
    .map(topic => `<a class="pick" href="${base}${topic.id}"><h3>${escapeHtml(topic.title)}</h3><p>${flat(site, topic.answer)}</p>${tagsHtml(site, topic, false)}</a>`)
    .join('');
  const sections = content.site.sections
    .map(section => `<section class="sec" id="sec-${section.id}"><h2>${escapeHtml(section.title)}</h2><p>${escapeHtml(section.blurb)}</p><div class="list">${inSection(section.id).map(topic => row(site, topic)).join('')}</div></section>`)
    .join('\n');
  const body = `<section class="hero"><div class="wrap">
  <h1>${escapeHtml(s.heading!)}</h1>
  <p>${escapeHtml(s.intro!)}</p>
  <label class="search">${SEARCH_ICON(20)}<input id="q" type="search" placeholder="${escapeHtml(s.searchHelp!)}" autocomplete="off" aria-label="${escapeHtml(s.searchHelp!)}"></label>
  <nav class="browse" aria-label="${escapeHtml(s.tags!)}">${browse}</nav>
</div></section>
<main><div class="wrap cols"><nav class="rail" aria-label="${escapeHtml(s.sections!)}"><h2>${escapeHtml(s.sections!)}</h2>${rail}</nav><div id="lists">
<section class="sec"><h2>${escapeHtml(s.mostAsked!)}</h2><div class="picks">${picks}</div></section>
${mapsHtml(site)}
${sections}
</div></div></main>`;
  // The site's name, for the line a search engine shows above a result. Google reads it from the home page of
  // the hostname only, which is this page: / is sent here. "url" is that top address, as Google asks, and the
  // hostname is offered as a second name. A translation's home page has no block, so the site has one name.
  const address = new URL(content.site.url);
  const website =
    content.lang.code === BASE_LANGUAGE
      ? pageData({
          '@type': 'WebSite',
          name: content.site.name,
          alternateName: address.hostname,
          url: `${address.origin}/`,
          inLanguage: site.languages?.map(other => other.code) ?? content.lang.code,
          publisher: publisherData(content.site),
        })
      : undefined;
  return page(site, { title: s.homeTitle!, description: s.description!, path: '', body, ownSearch: true, head: website });
}

/** Shown for an address that has no page. It offers search, the list of topics and the most asked topics. */
export function notFoundPage(site: Build): string {
  const { content, base } = site;
  const s = content.site.strings;
  const picks = content.site.popular.map(id => slimRow(site, content.byId.get(id)!)).join('');
  const body = `<main><div class="wrap notfound"><h1>${escapeHtml(s.notFound!)}</h1><p>${escapeHtml(s.notFoundHint!)}</p>
  <p class="ways2"><a class="btn" href="${base}?find=1" data-find>${SEARCH_ICON(16)}${escapeHtml(s.searchHelp!)}</a><a class="btn ghost" href="${base}">${escapeHtml(s.allTopics!)}</a></p>
  <section class="rel"><h2>${escapeHtml(s.mostAsked!)}</h2><div class="list">${picks}</div></section>
</div></main>`;
  return page(site, { title: `${s.notFound} · ${content.site.name}`, description: s.notFoundHint!, path: '', body, unlisted: true, missing: true });
}

/** What the browser needs to search and to draw results. */
export function searchData(site: Build): { tags: Record<string, string>; strings: Record<string, string>; popular: string[]; docs: SearchDoc[] } {
  const { content } = site;
  const s = content.site.strings;
  const docs = content.topics.map(topic => ({
    id: topic.id,
    title: topic.title,
    answerHtml: flat(site, topic.answer),
    answer: plain(topic.answer),
    tags: topic.tags,
    keywords: topic.keywords,
    body: topicWords(content, topic).slice(1).map(plain).join(' '),
  }));
  const strings = Object.fromEntries(['results', 'resultsTag', 'tagged', 'none', 'allResults', 'mostAsked', 'write'].map(key => [key, s[key]!]));
  return { tags: tagTitles(content), strings, popular: content.site.popular, docs };
}

/**
 * The colors each app icon lends the pages, used the way the app uses them: `light` is the accent in light,
 * `dark` the accent in dark, and `onDark` the color of text drawn on the dark accent (white in light).
 * The default icon's values apply when no icon is named.
 */
export function themeCss(themes: Theme[]): string {
  return [...themes]
    .sort((a, b) => Number(!!b.default) - Number(!!a.default))
    .map(({ id, accent, default: standard }) => {
      const root = standard ? ':root' : `:root[data-icon="${id}"]`;
      const light = `--accent:${accent.light};--on-accent:#ffffff`;
      const dark = `--accent:${accent.dark};--on-accent:${accent.onDark}`;
      return `${root}{${light}}\n@media (prefers-color-scheme:dark){${root}:not([data-theme="light"]){${dark}}}\n${root}[data-theme="dark"]{${dark}}`;
    })
    .join('\n');
}

/**
 * The address of every page a search engine should know, in every language: the home page and each topic that is
 * not a draft. A page says when it last changed where git knows; search engines use that to choose what to read again.
 */
export function siteMap(contents: Content[]): string {
  const pages = contents.flatMap(content => [{ url: content.url, date: content.updated?.get('') }, ...content.topics.filter(topic => !topic.draft).map(topic => ({ url: content.url + topic.id, date: content.updated?.get(topic.id) }))]);
  const lines = pages.map(({ url, date }) => `  <url><loc>${escapeHtml(url)}</loc>${date ? `<lastmod>${escapeHtml(date)}</lastmod>` : ''}</url>`);
  return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${lines.join('\n')}\n</urlset>\n`;
}
