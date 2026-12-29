// Loads everything the help center is made of and checks that it fits together.

import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { buttonNames, isWebLink, labels, linkTargets, linkedTopic } from './inline.ts';
import { parseTopic } from './topic.ts';
import { TOPIC_TYPES, type Media, type MediaManifest, type Site, type Theme, type Topic } from './types.ts';

export const HELP_DIR = join(import.meta.dirname, '..');

export interface Content {
  site: Site;
  themes: Theme[];
  media: MediaManifest;
  /** Every topic, in the order the sections list them. */
  topics: Topic[];
  byId: Map<string, Topic>;
  sectionOf: Map<string, string>;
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

/** Every file the built site needs from the media folder. */
export function usedMedia(content: Content): Set<string> {
  const files = new Set<string>();
  const add = (file: string) => {
    files.add(file);
    if (isClip(file)) files.add(stillOf(file));
  };
  for (const topic of content.topics) for (const media of topicMedia(topic)) add(media.file);
  for (const map of content.site.maps) add(map.image);
  for (const theme of content.themes) add(theme.icon);
  for (const file of Object.values(content.site.buttons)) add(file);
  return files;
}

export function loadContent(dir = HELP_DIR): Content {
  const site = readJson<Site>(join(dir, 'content/site.json'));
  // HELP_URL serves the site at another address for one build, to show it to the team before it has its own
  // address. Search engines are kept out there, so they do not list pages at an address that will go away.
  // cloudflare.config.ts reads HELP_URL too.
  if (process.env.HELP_URL) {
    site.url = process.env.HELP_URL;
    site.temporary = true;
  }
  const themes = readJson<Theme[]>(join(dir, 'content/themes.json'));
  const media = readJson<MediaManifest>(join(dir, 'media.json'));
  const topicsDir = join(dir, 'content/topics');
  const parsed = new Map<string, Topic>();
  for (const file of readdirSync(topicsDir).sort()) {
    if (!file.endsWith('.md')) continue;
    const id = file.slice(0, -3);
    parsed.set(id, parseTopic(id, readFileSync(join(topicsDir, file), 'utf8')));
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
  return { site, themes, media, topics, byId: parsed, sectionOf };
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
