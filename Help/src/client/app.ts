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
  (loading ??= fetch(`${base}assets/search.json`)
    .then(response => response.json() as Promise<Data>)
    .then(data => ({ data, index: buildIndex(data.docs, data.tags) })));

const rowHtml = (doc: SearchDoc, data: Data) =>
  `<a class="row" href="${base}${doc.id}"><h3>${escapeHtml(doc.title)}</h3><p>${doc.answerHtml}</p><span class="tags">${doc.tags.map(tag => `<span class="tag">${escapeHtml(data.tags[tag] ?? tag)}</span>`).join('')}</span><span class="go sep" aria-hidden="true">›</span></a>`;

const popular = (data: Data) => data.popular.flatMap(id => data.docs.find(doc => doc.id === id) ?? []);
const writeLink = (data: Data, cls: string) => `<a class="${cls}" href="${escapeHtml(contactUrl())}">${escapeHtml(data.strings.write!)}</a>`;
const foundHtml = (doc: SearchDoc) => `<a href="${base}${doc.id}"><h3>${escapeHtml(doc.title)}</h3><p>${doc.answerHtml}</p></a>`;

// ---- Search from any page. On the home page the button moves to the large search box.
const find = byId<HTMLAnchorElement>('find');
const finder = byId('finder');
const fq = byId<HTMLInputElement>('fq');
const found = byId('found');
const homeBox = byId<HTMLInputElement>('q');
const MOST = 6;

function closeFinder(returnFocus = false) {
  if (!finder || !find || !fq || !found || finder.hidden) return;
  finder.hidden = true;
  find.setAttribute('aria-expanded', 'false');
  fq.value = '';
  found.innerHTML = '';
  if (returnFocus) find.focus();
}

function openFinder() {
  if (homeBox) {
    scrollTo(0, 0);
    homeBox.focus();
    return;
  }
  if (!finder || !find || !fq) return;
  finder.hidden = false;
  find.setAttribute('aria-expanded', 'true');
  fq.focus();
  void load();
}

async function showFound() {
  if (!fq || !found) return;
  const text = fq.value.trim();
  if (!text) {
    found.innerHTML = '';
    return;
  }
  const { data, index } = await load();
  if (fq.value.trim() !== text) return;
  const hits = search(index, text);
  const more = hits.length > MOST ? `<a class="all" href="${base}?q=${encodeURIComponent(text)}">${fill(data.strings.allResults!, { n: hits.length })}</a>` : '';
  // A search that finds nothing still offers the most asked topics and a way to write to us.
  found.innerHTML = hits.length
    ? hits.slice(0, MOST).map(foundHtml).join('') + more
    : `<p class="none">${escapeHtml(data.strings.none!)}</p>${writeLink(data, 'all')}<p class="foundhead">${escapeHtml(data.strings.mostAsked!)}</p>${popular(data).map(foundHtml).join('')}`;
}

find?.addEventListener('click', event => {
  event.preventDefault();
  if (finder?.hidden === false) closeFinder(true);
  else openFinder();
});
// Any other "Search help" link on a page, such as the one on the page for an address that does not exist.
for (const link of document.querySelectorAll('[data-find]'))
  link.addEventListener('click', event => {
    event.preventDefault();
    openFinder();
  });
fq?.addEventListener('input', () => void showFound());
fq?.addEventListener('keydown', event => {
  if (event.key === 'Enter') found?.querySelector('a')?.click();
});
document.addEventListener('keydown', event => {
  const typing = /^(INPUT|TEXTAREA)$/.test((document.activeElement as HTMLElement | null)?.tagName ?? '');
  if (event.key === 'Escape') closeFinder(true);
  else if (event.key === '/' && !typing) {
    event.preventDefault();
    openFinder();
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
