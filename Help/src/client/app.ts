// The browser script for every help page. This file is search: from any page, and the home page's results, tag
// filter and map tabs. media.ts is pictures and clips; page.ts is the share button, the app icon and light or dark.

import { escapeHtml, fill } from '../inline.ts';
import { buildIndex, search, type SearchDoc, type SearchIndex } from '../search.ts';
import { base, byId, contactUrl } from './dom.ts';
import './media.ts';
import './page.ts';

interface Data {
  tags: Record<string, string>;
  strings: Record<string, string>;
  /** The most asked topics, offered when a search finds nothing. */
  popular: string[];
  docs: SearchDoc[];
}

let loading: Promise<{ data: Data; index: SearchIndex }> | undefined;
const load = () =>
  (loading ??= fetch(`${base}search.json`)
    .then(response => response.json() as Promise<Data>)
    .then(data => ({ data, index: buildIndex(data.docs, data.tags) }))
    .catch(error => {
      // A fetch that failed, such as with no connection, is tried again by the next search.
      loading = undefined;
      throw error;
    }));

const rowHtml = (doc: SearchDoc, data: Data) =>
  `<a class="row" href="${base}${doc.id}"><h3>${escapeHtml(doc.title)}</h3><p>${doc.answerHtml}</p><span class="tags">${doc.tags.map(tag => `<span class="tag">${escapeHtml(data.tags[tag] ?? tag)}</span>`).join('')}</span><span class="go sep" aria-hidden="true">›</span></a>`;

const popular = (data: Data) => data.popular.flatMap(id => data.docs.find(doc => doc.id === id) ?? []);
const writeLink = (data: Data, cls: string) => `<a class="${cls}" href="${escapeHtml(contactUrl())}">${escapeHtml(data.strings.write!)}</a>`;
const foundHtml = (doc: SearchDoc) => `<a href="${base}${doc.id}"><h3>${escapeHtml(doc.title)}</h3><p>${doc.answerHtml}</p></a>`;

// ---- Search from any page: a field in the top bar that grows in place. The home page has its own large box.
const bar = document.querySelector<HTMLElement>('.top');
const find = byId<HTMLFormElement>('find');
const fq = byId<HTMLInputElement>('fq');
const found = byId('found');
const findClose = byId<HTMLButtonElement>('findclose');
const homeBox = byId<HTMLInputElement>('q');
const MOST = 6;
const inApp = 'app' in document.documentElement.dataset;
/** The app has its own search bar, so the page shows no field of its own. */
const appSearches = document.documentElement.dataset.search === 'app';

/** The field says "Search" while it is small, and "Search help" once it has the room. */
function nameField(open: boolean) {
  if (fq) fq.placeholder = (open || inApp ? fq.dataset.long : fq.dataset.short) ?? fq.placeholder;
}

/** Keeps the results above the keyboard: the room is what the screen shows under the field. */
function fitFound() {
  if (!found || !find) return;
  const shown = window.visualViewport?.height ?? innerHeight;
  found.style.setProperty('--room', `${Math.max(160, Math.round(shown - find.getBoundingClientRect().bottom - 18))}px`);
}

function openFinder() {
  if (!bar || !fq || bar.classList.contains('finding')) return;
  bar.classList.add('finding');
  if (findClose) findClose.hidden = false;
  nameField(true);
  fitFound();
  void load();
}

function closeFinder() {
  if (!bar || !fq || !found || !bar.classList.contains('finding')) return;
  bar.classList.remove('finding');
  if (findClose) findClose.hidden = true;
  fq.value = '';
  found.innerHTML = '';
  nameField(false);
  fq.blur();
}

/** Puts the cursor in the search field: the page's own large box where it has one. */
function focusSearch() {
  if (homeBox) {
    scrollTo(0, 0);
    homeBox.focus();
  } else fq?.focus();
}

/** The results for `text`, as the list under the field. `most` is how many to show before a link to the rest. */
async function foundFor(text: string, most: number): Promise<string> {
  const { data, index } = await load();
  const hits = search(index, text);
  const more = hits.length > most ? `<a class="all" href="${base}?q=${encodeURIComponent(text)}">${fill(data.strings.allResults!, { n: hits.length })}</a>` : '';
  // A search that finds nothing still offers the most asked topics and a way to write to us.
  return hits.length
    ? hits.slice(0, most).map(foundHtml).join('') + more
    : `<p class="none">${escapeHtml(data.strings.none!)}</p>${writeLink(data, 'all')}<p class="foundhead">${escapeHtml(data.strings.mostAsked!)}</p>${popular(data).map(foundHtml).join('')}`;
}

async function showFound() {
  if (!fq || !found) return;
  const text = fq.value.trim();
  if (!text) {
    found.innerHTML = '';
    return;
  }
  const html = await foundFor(text, MOST);
  if (fq.value.trim() !== text) return;
  found.innerHTML = html;
  fitFound();
}

// ---- Search from the app's own search bar. The app opens a page with ?search=app, the page then shows no field
// of its own, and the app passes what is typed to this function. The results take the place of the page, as a
// list, and an empty text puts the page back where the reader was. An app that is already in people's hands
// keeps calling this, so its name and what it does have to stay.
let asked = '';
let before: number | undefined;
// Where the reader last left the page, noted as they scroll. A search starts from this, not from where the page
// says it is when the first letter arrives: in the app that reading was at times 90 to 230 px too far down, on
// the first search of a long page, and the reader came back from the search that much lower.
let settled = scrollY;
let noting = true;
window.addEventListener('scroll', () => noting && before === undefined && (settled = scrollY), { passive: true });

/**
 * Where the reader was before the results took the page's place, kept with the page's entry in the browser's
 * history. Opening a result and coming back shows the page again, and the browser would then scroll it to where
 * the results list was. So from the first result on, the page says it restores its own position, and does.
 */
function remember(position: number | undefined) {
  const { helpScroll: _, ...rest } = (history.state ?? {}) as Record<string, unknown>;
  if (position !== undefined) history.scrollRestoration = 'manual';
  history.replaceState(position === undefined ? rest : { ...rest, helpScroll: position }, '');
}
// The browser gets the job back when the reader next touches the page or leaves it, with no results showing.
// Sooner is too soon: Safari scrolls a page that comes back about 50 ms after it has told the page so, and
// would undo ours. Later is too late: Back from a link to a place on the same page needs the browser's scroll.
const handBack = () => {
  if (before === undefined) history.scrollRestoration = 'auto';
};
for (const type of ['pointerdown', 'keydown', 'pagehide']) window.addEventListener(type, handBack, { capture: true });

async function helpSearch(text: unknown): Promise<void> {
  if (!found) return;
  const page = document.documentElement;
  asked = typeof text === 'string' ? text.trim() : '';
  const wanted = asked;
  if (!wanted) {
    if (before === undefined) return;
    page.classList.remove('searching');
    found.innerHTML = '';
    scrollTo({ top: before, behavior: 'instant' });
    settled = before;
    before = undefined;
    remember(undefined);
    // The results list's last scroll can still be on its way, and is not where the reader left the page.
    noting = false;
    requestAnimationFrame(() => requestAnimationFrame(() => (noting = true)));
    return;
  }
  const html = await foundFor(wanted, Infinity);
  if (asked !== wanted) return;
  if (before === undefined) {
    before = settled;
    remember(before);
    // A picture open at full size would stay on top of the results, and keep them out of reach.
    document.querySelector<HTMLDialogElement>('dialog.viewer[open]')?.close();
  }
  found.innerHTML = html;
  page.classList.add('searching');
  scrollTo({ top: 0, behavior: 'instant' });
}
// The whole list changes with every letter, which is too much to read out each time.
if (appSearches) found?.removeAttribute('aria-live');
// A page the reader left through a result and came back to: put it where it was before the search.
const left = (history.state as { helpScroll?: unknown } | null)?.helpScroll;
if (typeof left === 'number') {
  scrollTo({ top: left, behavior: 'instant' });
  settled = left;
  // A page that was still too short to scroll that far gets a second try once everything has loaded, unless
  // the reader has moved it since.
  const reached = scrollY;
  if (reached !== left)
    window.addEventListener('load', () => before === undefined && scrollY === reached && scrollTo({ top: left, behavior: 'instant' }), { once: true });
  remember(undefined);
}
(window as unknown as { helpSearch: typeof helpSearch }).helpSearch = helpSearch;

nameField(false);
fq?.addEventListener('focus', openFinder);
fq?.addEventListener('input', () => {
  // Text can arrive without the cursor, such as from dictation or a password manager.
  openFinder();
  void showFound();
});
findClose?.addEventListener('click', closeFinder);
// Return opens the first result. Before the results are in, the form goes to the home page, which searches.
find?.addEventListener('submit', event => {
  const first = found?.querySelector<HTMLAnchorElement>('a');
  if (first || !fq?.value.trim()) event.preventDefault();
  first?.click();
});
// The field closes when the reader moves on: to another part of the page, or away from an empty field. A tap
// on a result takes the cursor out of the field too, so a field with text stays open for that tap to land.
bar?.addEventListener('focusout', event => {
  const next = event.relatedTarget as Node | null;
  if (next ? !bar.contains(next) : !fq?.value.trim()) closeFinder();
});
document.addEventListener('pointerdown', event => {
  if (!bar?.contains(event.target as Node)) closeFinder();
});
window.visualViewport?.addEventListener('resize', () => {
  if (bar?.classList.contains('finding')) fitFound();
});
// A page that comes back with the browser's back button starts with its field closed.
window.addEventListener('pageshow', event => {
  if (!event.persisted) return;
  closeFinder();
  void helpSearch('');
});
// Any other "Search help" link on a page, such as the one on the page for an address that does not exist.
for (const link of document.querySelectorAll('[data-find]'))
  link.addEventListener('click', event => {
    event.preventDefault();
    focusSearch();
  });
document.addEventListener('keydown', event => {
  const typing = /^(INPUT|TEXTAREA)$/.test((document.activeElement as HTMLElement | null)?.tagName ?? '');
  if (event.key === 'Escape') closeFinder();
  else if (event.key === '/' && !typing && !appSearches) {
    event.preventDefault();
    focusSearch();
  }
});

// ---- The home page: results as you type, and topics by tag.
const lists = byId('lists');
if (homeBox && lists) {
  const sections = lists.innerHTML;
  const params = new URLSearchParams(location.search);
  let query = params.get('q') ?? '';
  let tag = params.get('tag') ?? '';
  const tagLinks = [...document.querySelectorAll<HTMLAnchorElement>('[data-tag]')];

  const show = async () => {
    for (const link of tagLinks) link.setAttribute('aria-current', String(link.dataset.tag === tag));
    const next = new URLSearchParams();
    if (query) next.set('q', query);
    if (tag) next.set('tag', tag);
    history.replaceState(null, '', `${location.pathname}${next.size ? `?${next}` : ''}`);
    if (!query && !tag) {
      lists.innerHTML = sections;
      return;
    }
    const { data, index } = await load();
    const hits = (query ? search(index, query) : data.docs).filter(doc => !tag || doc.tags.includes(tag));
    const name = data.tags[tag] ?? tag;
    const heading = query ? fill(tag ? data.strings.resultsTag! : data.strings.results!, { q: query, tag: name }) : fill(data.strings.tagged!, { tag: name });
    const rows = (docs: SearchDoc[]) => `<div class="list">${docs.map(doc => rowHtml(doc, data)).join('')}</div>`;
    const nothing = `<p>${escapeHtml(data.strings.none!)}</p><p class="nonewrite">${writeLink(data, 'ln')}</p></section><section class="sec"><h2>${escapeHtml(data.strings.mostAsked!)}</h2>${rows(popular(data))}`;
    lists.innerHTML = `<section class="sec"><h2>${heading}</h2>${hits.length ? rows(hits) : nothing}</section>`;
  };

  homeBox.value = query;
  homeBox.addEventListener('input', () => {
    query = homeBox.value.trim();
    void show();
  });
  for (const link of tagLinks)
    link.addEventListener('click', event => {
      event.preventDefault();
      tag = tag === link.dataset.tag ? '' : (link.dataset.tag ?? '');
      void show();
    });
  // A section link leaves the results first, then goes to the section.
  for (const link of document.querySelectorAll<HTMLAnchorElement>('.rail a'))
    link.addEventListener('click', event => {
      if (!query && !tag) return;
      event.preventDefault();
      query = tag = homeBox.value = '';
      void show().then(() => document.querySelector(link.getAttribute('href')!)?.scrollIntoView());
    });
  // The tabs over the screen maps.
  lists.addEventListener('click', event => {
    const tab = (event.target as HTMLElement).closest<HTMLElement>('[data-map]');
    if (!tab) return;
    for (const other of lists.querySelectorAll('[data-map]')) other.setAttribute('aria-selected', String(other === tab));
    for (const panel of lists.querySelectorAll<HTMLElement>('[data-panel]')) panel.classList.toggle('on', panel.dataset.panel === tab.dataset.map);
  });
  if (query || tag) void show();
  if (params.has('find')) homeBox.focus();
}
