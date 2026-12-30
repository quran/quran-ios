// Loads everything the help center is made of and checks that it fits together.

import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { buttonNames, isWebLink, labels, linkTargets, linkedTopic, plain } from './inline.ts';
import { parseTopic } from './topic.ts';
import { TOPIC_TYPES, type Lang, type Media, type MediaManifest, type Site, type Theme, type Topic } from './types.ts';

export const HELP_DIR = join(import.meta.dirname, '..');

export interface Content {
  /** The language of this content. English is the base that the others translate. */
  lang: Lang;
  /** The address of this language's home page: the site's address, then the language's folder if it has one. */
  url: string;
  site: Site;
  themes: Theme[];
  media: MediaManifest;
  /** Every topic, in the order the sections list them. */
  topics: Topic[];
  byId: Map<string, Topic>;
  sectionOf: Map<string, string>;
  /** For a translation: the words of its own site.json, as written, to see what it has not translated yet. */
  words?: SiteWords;
  /**
   * When each page last changed, from git, by the page's path after this language's address: a topic's id, or ""
   * for the home page. The date is as git writes it, such as 2026-12-29T10:00:00+02:00. A page git has no
   * history for is not in it. See dates.ts.
   */
  updated?: Map<string, string>;
}

const readJson = <T>(path: string) => JSON.parse(readFileSync(path, 'utf8')) as T;

/** The still picture a clip shows before it plays, and where motion is reduced. */
export const stillOf = (clip: string) => clip.replace(/\.mp4$/, '-still.jpg');
export const isClip = (file: string) => file.endsWith('.mp4');

/**
 * The pictures of a topic in the groups the page draws them in: a row of its own, or the pictures of 1 step or note.
 * A group is side by side where the screen is wide enough, and a row to swipe on a phone.
 */
export function mediaRows(topic: Topic): Media[][] {
  return [
    ...topic.blocks.flatMap(block => (block.kind === 'media' ? [block.items] : block.kind === 'steps' ? block.items.map(step => step.media) : [])),
    ...topic.know.map(note => note.media),
  ].filter(row => row.length);
}

export function topicMedia(topic: Topic): Media[] {
  return mediaRows(topic).flat();
}

/** Every sentence of a topic that a reader sees, without picture descriptions. */
export function topicText(topic: Topic): string[] {
  const captions = (media: Media[]) => media.flatMap(item => (item.caption ? [item.caption] : []));
  return [
    topic.answer,
    ...topic.blocks.flatMap(block =>
      block.kind === 'text' || block.kind === 'warning' ? [block.text] : block.kind === 'table' ? [...block.head, ...block.rows.flat()] : block.kind === 'steps' ? block.items.flatMap(step => [step.text, ...captions(step.media)]) : captions(block.items),
    ),
    ...topic.know.flatMap(note => [note.text, ...captions(note.media)]),
  ];
}

/**
 * Every word a topic's page shows, for search: its own sentences, what it needs, and the map it draws.
 */
export function topicWords({ site }: Content, topic: Topic): string[] {
  const map = site.maps.find(item => item.id === topic.map);
  return [...topicText(topic), ...topic.needs.map(id => site.needs[id] ?? ''), ...(map?.spots.flatMap(spot => [spot.label, spot.does ?? '']) ?? [])].filter(Boolean);
}

/**
 * The file to show for a picture in this content's language. A translation names the same files as English;
 * when the media list has the file with the language's code in front, such as ar-sign-in-1.jpg, that one is
 * shown. So pictures can be retaken in a language one at a time, with no change to its topics.
 */
export function localFile({ lang, media }: Content, file: string): string {
  const own = `${lang.code}-${file}`;
  return lang.code !== BASE_LANGUAGE && media.files[own] ? own : file;
}

/**
 * The address of a picture or a clip, after img/: its name, then ?v= and the start of its checksum from media.json,
 * such as sign-in-1.jpg?v=3f2a9c1b. A browser keeps a picture for a year, so the rule is that a picture is never
 * changed in place: a changed one gets a new name. This is the second safeguard: a picture that was changed in
 * place by mistake still gets a new address. The file's own name is left alone, so an address from an older page
 * still finds the picture.
 */
export function servedFile({ media }: Content, file: string): string {
  const sum = media.files[file]?.sha256;
  return sum ? `${file}?v=${sum.slice(0, 8)}` : file;
}

/** Every file the built site needs from the media folder for this content. */
export function usedMedia(content: Content): Set<string> {
  const files = new Set<string>();
  const add = (name: string) => {
    const file = localFile(content, name);
    files.add(file);
    if (isClip(file)) files.add(stillOf(file));
  };
  for (const topic of content.topics) for (const media of topicMedia(topic)) add(media.file);
  for (const map of content.site.maps) add(map.image);
  for (const theme of content.themes) add(theme.icon);
  for (const file of Object.values(content.site.buttons)) add(file);
  return files;
}

/** The language the topics are written in first. Its files are in content/ itself, and its pages at the site's address. */
export const BASE_LANGUAGE = 'en';

/** The words of a translation's site.json: the same things as content/site.json, by id, in that language. */
interface SiteWords {
  name?: string;
  typeLabels?: Site['typeLabels'];
  strings?: Record<string, string>;
  needs?: Record<string, string>;
  tags?: Record<string, string>;
  sections?: Record<string, { title: string; blurb: string }>;
  /** A map can also name its own picture and its own places for the numbers, because a screen flips in Arabic. */
  maps?: Record<string, { title: string; alt: string; image?: string; spots: { label: string; does?: string; x?: number; y?: number }[] }>;
}

/** The languages that can be built: English, then each language of site.json that has a folder in content/. */
export function languages(dir = HELP_DIR): string[] {
  const site = readJson<Site>(join(dir, 'content/site.json'));
  return [BASE_LANGUAGE, ...Object.keys(site.languages).filter(code => code !== BASE_LANGUAGE && existsSync(join(dir, 'content', code, 'site.json')))];
}

/** content/site.json with a translation's words put in place of the English ones. What a translation lacks stays English. */
function translateSite(site: Site, words: SiteWords): Site {
  return {
    ...site,
    name: words.name ?? site.name,
    typeLabels: { ...site.typeLabels, ...words.typeLabels },
    strings: { ...site.strings, ...words.strings },
    needs: { ...site.needs, ...words.needs },
    tags: site.tags.map(tag => ({ ...tag, title: words.tags?.[tag.id] ?? tag.title })),
    sections: site.sections.map(section => ({ ...section, ...words.sections?.[section.id] })),
    maps: site.maps.map(map => {
      const own = words.maps?.[map.id];
      if (!own) return map;
      return { ...map, title: own.title, alt: own.alt, image: own.image ?? map.image, spots: map.spots.map((spot, index) => ({ ...spot, ...own.spots[index] })) };
    }),
  };
}

export function loadContent(dir = HELP_DIR, code = BASE_LANGUAGE): Content {
  const english = readJson<Site>(join(dir, 'content/site.json'));
  // HELP_URL serves the site at another address for one build, to show it to the team before it has its own
  // address. Search engines are kept out there, so they do not list pages at an address that will go away.
  // cloudflare.config.ts reads HELP_URL too.
  if (process.env.HELP_URL) {
    english.url = process.env.HELP_URL;
    english.temporary = true;
  }
  const base = code === BASE_LANGUAGE;
  const folder = base ? join(dir, 'content') : join(dir, 'content', code);
  const words = base ? undefined : readJson<SiteWords>(join(folder, 'site.json'));
  const site = words ? translateSite(english, words) : english;
  const lang: Lang = { code, ...(english.languages[code] ?? { name: code, dir: 'ltr' }) };
  const themes = readJson<Theme[]>(join(dir, 'content/themes.json'));
  const media = readJson<MediaManifest>(join(dir, 'media.json'));
  const topicsDir = join(folder, 'topics');
  const parsed = new Map<string, Topic>();
  for (const file of existsSync(topicsDir) ? readdirSync(topicsDir).sort() : []) {
    if (!file.endsWith('.md')) continue;
    const id = file.slice(0, -3);
    // The one heading of a topic is this language's "Good to know".
    parsed.set(id, parseTopic(id, readFileSync(join(topicsDir, file), 'utf8'), site.strings.know));
  }
  const sectionOf = new Map<string, string>();
  const topics: Topic[] = [];
  for (const section of site.sections) {
    for (const id of section.topics) {
      const topic = parsed.get(id);
      if (topic && !sectionOf.has(id)) topics.push(topic);
      sectionOf.set(id, sectionOf.has(id) ? `${sectionOf.get(id)}, ${section.id}` : section.id);
    }
  }
  return { lang, url: base ? site.url : `${site.url}${code}/`, site, themes, media, topics, byId: parsed, sectionOf, ...(words ? { words } : {}) };
}

/** Returns what is wrong with the content, one line per problem. An empty list means it is ready to build. */
export function checkContent(content: Content): string[] {
  const { site, themes, media, byId, sectionOf } = content;
  const problems: string[] = [];
  const tagIds = new Set(site.tags.map(tag => tag.id));
  const knownTopic = (id: string, where: string) => {
    if (!byId.has(id)) problems.push(`${where}: there is no topic "${id}".`);
  };
  const knownFile = (file: string, where: string) => {
    if (!media.files[file]) problems.push(`${where}: "${file}" is not in media.json. Add it with: bun run media add <file>`);
  };

  if (!site.url.endsWith('/')) problems.push('site.json: "url" ends with a slash.');
  if (!isWebLink(site.contact?.form ?? '') || !site.contact.appField) problems.push('site.json: "contact" needs "form", the address of the Contact Us form, and "appField", the form field the app fills in.');
  if (!/^\d+$/.test(site.appStoreId ?? '')) problems.push('site.json: "appStoreId" is the number of the app in the App Store, such as 1118663303.');
  // The page draws this sentence from an attribute, which holds plain words only.
  if (site.strings.stuckApp && plain(site.strings.stuckApp) !== site.strings.stuckApp) problems.push('site.json: "stuckApp" is plain words, with no bold label, link or button picture.');
  if (!site.appName) problems.push('site.json: "appName" is the name of the app as the App Store writes it.');
  if (!site.publisher?.name || !isWebLink(site.publisher.url ?? '')) problems.push('site.json: "publisher" needs "name", who publishes the app, and "url", their address.');
  if (site.indexNowKey !== undefined && !/^[A-Za-z0-9-]{8,128}$/.test(site.indexNowKey)) problems.push('site.json: "indexNowKey" is 8 to 128 letters, digits and hyphens.');
  for (const [id, sections] of sectionOf) {
    if (!byId.has(id)) problems.push(`site.json: section "${sections}" lists "${id}", which has no file in content/topics.`);
    else if (sections.includes(',')) problems.push(`site.json: "${id}" is listed in more than one section: ${sections}.`);
  }
  for (const id of site.popular) knownTopic(id, 'site.json popular');
  for (const map of site.maps) {
    knownFile(map.image, `site.json map "${map.id}"`);
    for (const spot of map.spots) for (const id of spot.topics) knownTopic(id, `site.json map "${map.id}", spot "${spot.label}"`);
  }
  for (const [name, file] of Object.entries(site.buttons)) knownFile(file, `site.json button "${name}"`);
  for (const key of TOPIC_TYPES) if (!site.typeLabels[key]) problems.push(`site.json: typeLabels has no "${key}".`);

  const themeIds = new Set<string>();
  if (themes.filter(theme => theme.default).length !== 1) problems.push('themes.json: exactly 1 theme is the default.');
  for (const theme of themes) {
    if (themeIds.has(theme.id)) problems.push(`themes.json: "${theme.id}" is listed twice.`);
    themeIds.add(theme.id);
    knownFile(theme.icon, `themes.json "${theme.id}"`);
    for (const color of [theme.accent.light, theme.accent.dark, theme.accent.onDark])
      if (!/^#[0-9a-f]{6}$/i.test(color)) problems.push(`themes.json "${theme.id}": "${color}" is not a color such as #1B6B71.`);
  }

  for (const [id, topic] of byId) {
    const at = `${id}.md`;
    if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(id)) problems.push(`${at}: a file name uses small letters, digits and hyphens, because it becomes the link.`);
    if (!sectionOf.has(id)) problems.push(`${at}: no section in site.json lists this topic.`);
    if (!topic.tags.length) problems.push(`${at}: a topic needs at least 1 tag.`);
    for (const tag of topic.tags) if (!tagIds.has(tag)) problems.push(`${at}: there is no tag "${tag}" in site.json.`);
    for (const other of topic.related) {
      knownTopic(other, `${at} related`);
      if (other === id) problems.push(`${at}: a topic cannot be related to itself.`);
    }
    for (const need of topic.needs) if (!site.needs[need]) problems.push(`${at}: there is no "${need}" under "needs" in site.json. Known: ${Object.keys(site.needs).join(', ')}.`);
    if (topic.map && !site.maps.some(map => map.id === topic.map)) problems.push(`${at}: there is no map "${topic.map}" in site.json. Known: ${site.maps.map(map => map.id).join(', ')}.`);
    for (const item of topicMedia(topic)) {
      knownFile(item.file, at);
      const size = media.files[item.file];
      if (item.focus && (isClip(item.file) || (size && size.h < size.w * 1.6))) problems.push(`${at}: "${item.file}#${item.focus}" shows one end of a tall screenshot. This is a clip or a picture that is not tall, so remove "#${item.focus}".`);
      if (isClip(item.file)) knownFile(stillOf(item.file), `${at}, the still picture of ${item.file}`);
      if (!item.alt.trim()) problems.push(`${at}: "${item.file}" has no description. Say what the picture shows, for people who cannot see it.`);
    }
    for (const block of topic.blocks) if (block.kind === 'steps' && !block.items.length) problems.push(`${at}: a list has no items.`);
    for (const row of mediaRows(topic)) {
      const bare = row.filter(item => !item.caption);
      if (row.length > 1 && bare.length) problems.push(`${at}: pictures side by side each need a caption that says which picture is which, such as ![what it shows](file.jpg "Caption."). No caption: ${bare.map(item => item.file).join(', ')}.`);
    }
    for (const text of topicText(topic)) {
      for (const name of buttonNames(text)) if (!Object.hasOwn(site.buttons, name)) problems.push(`${at}: there is no button picture "{${name}}" in site.json. Known: ${Object.keys(site.buttons).join(', ')}.`);
      for (const target of linkTargets(text)) {
        const other = linkedTopic(target);
        if (other === id) problems.push(`${at}: a topic cannot link to itself.`);
        else if (other) knownTopic(other, `${at} link`);
        else if (!isWebLink(target)) problems.push(`${at}: a link goes to another topic by its file name, such as [Sign in](sign-in.md), or to an address that starts with https://. This one does not: "${target}".`);
      }
      if (/\*\*\s|\s\*\*(?=[\s.,;:)]|$)/.test(text) && labels(text).some(label => label !== label.trim())) problems.push(`${at}: a bold label has a space inside its marks: "${text.slice(0, 60)}…"`);
      if ((text.match(/\*\*/g)?.length ?? 0) % 2) problems.push(`${at}: a bold mark ** is not closed: "${text.slice(0, 60)}…"`);
    }
  }
  return problems;
}

/** What a sentence carries besides its words: its links and its button pictures, in order. */
const marks = (text: string) => [...linkTargets(text), ...buttonNames(text).map(name => `{${name}}`)].join(' ');

/** The parts of a topic that a translation must keep: everything but the words. */
function skeleton(topic: Topic): Record<string, string> {
  const media = (items: Media[]) => items.map(item => `${item.file}${item.focus ? `#${item.focus}` : ''}${item.caption ? ' with a caption' : ''}`).join(', ') || 'none';
  const parts: Record<string, string> = {
    'the type': topic.type,
    'the tags': topic.tags.join(', '),
    'the related topics': topic.related.join(', '),
    'what it needs': topic.needs.join(', '),
    'its map': topic.map ?? 'none',
    'draft': String(topic.draft),
    'the blocks, in order': topic.blocks.map(block => (block.kind === 'steps' ? (block.numbered ? 'numbered steps' : 'bulleted list') : block.kind)).join(', '),
    'the links and button pictures in the answer': marks(topic.answer),
    'the number of notes under Good to know': String(topic.know.length),
  };
  topic.blocks.forEach((block, index) => {
    const at = `block ${index + 1}`;
    if (block.kind === 'media') parts[`${at}, pictures`] = media(block.items);
    if (block.kind === 'text' || block.kind === 'warning') parts[`${at}, links and button pictures`] = marks(block.text);
    if (block.kind === 'table') {
      parts[`${at}, the table's size`] = `${block.rows.length} rows of ${block.head.length}`;
      parts[`${at}, links and button pictures`] = block.rows.flat().map(marks).join(' | ');
    }
    if (block.kind === 'steps') {
      parts[`${at}, the number of items`] = String(block.items.length);
      block.items.forEach((step, n) => {
        parts[`${at}, item ${n + 1}, pictures`] = media(step.media);
        parts[`${at}, item ${n + 1}, links and button pictures`] = marks(step.text);
      });
    }
  });
  topic.know.forEach((note, n) => {
    parts[`note ${n + 1}, warning or note`] = note.warning ? 'warning' : 'note';
    parts[`note ${n + 1}, pictures`] = media(note.media);
    parts[`note ${n + 1}, links and button pictures`] = marks(note.text);
  });
  return parts;
}

/**
 * Returns where a translation no longer matches English. A translated topic keeps everything but the words: the
 * header's ids, the blocks in the same order, the same steps, pictures, links and button pictures. So a step that
 * was dropped, or a link that was lost in translation, is caught here.
 */
export function checkTranslation(english: Content, translated: Content): string[] {
  const problems: string[] = [];
  const code = translated.lang.code;
  const words = translated.words ?? {};
  const lacks = (part: string, ids: string[], has: (id: string) => unknown) => {
    for (const id of ids) if (!has(id)) problems.push(`${code}/site.json: "${part}" has no "${id}".`);
  };
  lacks('strings', Object.keys(english.site.strings), id => words.strings?.[id]);
  lacks('typeLabels', Object.keys(english.site.typeLabels), id => words.typeLabels?.[id as keyof Site['typeLabels']]);
  lacks('needs', Object.keys(english.site.needs), id => words.needs?.[id]);
  lacks('tags', english.site.tags.map(tag => tag.id), id => words.tags?.[id]);
  lacks('sections', english.site.sections.map(section => section.id), id => words.sections?.[id]?.title && words.sections[id]!.blurb);
  lacks('maps', english.site.maps.map(map => map.id), id => words.maps?.[id]?.spots.length === english.site.maps.find(map => map.id === id)!.spots.length);
  for (const id of translated.byId.keys()) if (!english.byId.has(id)) problems.push(`${code}/topics/${id}.md: there is no English topic "${id}". A translation keeps the English file name.`);
  for (const [id, topic] of english.byId) {
    const other = translated.byId.get(id);
    if (!other) {
      problems.push(`${code}/topics/${id}.md is missing: every English topic needs its translation.`);
      continue;
    }
    const want = skeleton(topic);
    const have = skeleton(other);
    for (const part of new Set([...Object.keys(want), ...Object.keys(have)])) {
      if (want[part] !== have[part]) problems.push(`${code}/topics/${id}.md: ${part} differs from English. English: ${want[part] ?? 'nothing'}. Here: ${have[part] ?? 'nothing'}.`);
    }
  }
  return problems;
}
