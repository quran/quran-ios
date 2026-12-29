// Reads and writes one help topic as Markdown. The format is described in Help/README.md.
//
// A topic file is a header block, then the answer paragraph, then blocks in the order the page shows them:
// paragraphs, pictures, a table, numbered steps, a bulleted list of alternatives or a warning. "## Good to know"
// comes last: a bulleted list of notes, and warnings. A picture line indented under a step or a note belongs to it.

import { FOCUSES, TOPIC_TYPES, type Block, type Focus, type Media, type Note, type Step, type Topic, type TopicType } from './types.ts';

export class TopicError extends Error {
  constructor(id: string, line: number, message: string) {
    super(`${id}.md:${line}: ${message}`);
  }
}

/** The one heading a topic can have, in English. Another language passes its own, from "know" in its site strings. */
export const KNOW_HEADING = 'Good to know';
/** The line GitHub also draws as a warning box. The warning's text follows on lines that start with "> ". */
const WARNING = '> [!WARNING]';
const IMAGE = /^!\[(.*)\]\((\S+?)(?:\s+"(.*)")?\)$/;
const NUMBERED = /^\d+\.\s+(.*)$/;
const BULLET = /^-\s+(.*)$/;
const LIST_KEYS = new Set(['tags', 'keywords', 'related', 'needs']);
const KEYS = new Set(['title', 'type', 'map', 'draft', ...LIST_KEYS]);

export function parseTopic(id: string, source: string, heading = KNOW_HEADING): Topic {
  const lines = source.replace(/\r\n/g, '\n').split('\n');
  const fail = (index: number, message: string): never => {
    throw new TopicError(id, index + 1, message);
  };

  // Header: "key: value" lines between two "---" lines.
  if (lines[0] !== '---') fail(0, 'A topic starts with a header between two "---" lines.');
  const end = lines.indexOf('---', 1);
  if (end < 0) fail(0, 'The header has no closing "---" line.');
  const header = new Map<string, string>();
  for (let i = 1; i < end; i++) {
    const line = lines[i]!;
    if (!line.trim()) continue;
    const colon = line.indexOf(':');
    const key = line.slice(0, colon).trim();
    if (colon < 0 || !KEYS.has(key)) fail(i, `Unknown header line. Known keys: ${[...KEYS].join(', ')}.`);
    if (header.has(key)) fail(i, `"${key}" is in the header twice.`);
    header.set(key, line.slice(colon + 1).trim());
  }
  const list = (key: string) =>
    (header.get(key) ?? '')
      .split(',')
      .map(item => item.trim())
      .filter(Boolean);
  const title = header.get('title') ?? fail(0, 'The header needs a title.');
  const type = header.get('type') as TopicType | undefined;
  if (!type || !TOPIC_TYPES.includes(type)) fail(0, `The header needs a type: ${TOPIC_TYPES.join(', ')}.`);
  const draft = header.get('draft');
  if (draft !== undefined && draft !== 'true' && draft !== 'false') fail(0, 'draft is true or false.');

  // Body.
  const blocks: Block[] = [];
  const know: Note[] = [];
  let inKnow = false;
  let i = end + 1;
  const image = (index: number, text: string): Media => {
    const match = IMAGE.exec(text) ?? fail(index, 'A picture line looks like ![what it shows](file.jpg) or ![what it shows](file.jpg "caption").');
    // file.jpg#top or file.jpg#bottom names the end of a tall screenshot that the page shows.
    const [file, focus, ...more] = match[2]!.split('#');
    if (focus !== undefined && (more.length || !FOCUSES.includes(focus as Focus))) fail(index, `After "#" a picture line takes ${FOCUSES.join(' or ')}, such as file.jpg#top, to show only that end of the picture.`);
    const media: Media = { file: file!, alt: match[1]! };
    if (match[3]) media.caption = match[3];
    if (focus) media.focus = focus as Focus;
    return media;
  };
  const isBlank = (index: number) => !lines[index]!.trim();

  while (i < lines.length) {
    const line = lines[i]!;
    if (!line.trim()) {
      i++;
    } else if (/^\s/.test(line)) {
      // A list reads its own indented lines, so one that gets here has no step or note above it.
      fail(i, 'A line that starts with spaces belongs to the step or note right above it. Put it directly under that step or note, or remove the spaces.');
    } else if (line.startsWith('#')) {
      if (line !== `## ${heading}`) fail(i, `The only heading a topic can have is "## ${heading}".`);
      if (inKnow) fail(i, `"## ${heading}" is in the topic twice.`);
      inKnow = true;
      i++;
    } else if (line.startsWith('>')) {
      if (line.trim() !== WARNING) fail(i, `A line that starts with ">" is a warning: "${WARNING}", then its text on lines that start with "> ".`);
      i++;
      const parts: string[] = [];
      // Another "> [!WARNING]" line starts the next warning.
      while (i < lines.length && lines[i]!.startsWith('>') && lines[i]!.trim() !== WARNING) parts.push(lines[i++]!.slice(1).trim());
      const text = parts.filter(Boolean).join(' ');
      if (!text) fail(i - 1, `A warning needs its text on the next line, after "> ".`);
      if (inKnow) know.push({ text, media: [], warning: true });
      else blocks.push({ kind: 'warning', text });
    } else if (line.startsWith('![')) {
      if (inKnow) fail(i, `Under "## ${heading}", indent a picture under the note it belongs to.`);
      const items: Media[] = [];
      while (i < lines.length && lines[i]!.startsWith('![')) items.push(image(i, lines[i++]!));
      blocks.push({ kind: 'media', items });
    } else if (line.startsWith('|')) {
      if (inKnow) fail(i, `A table goes before "## ${heading}".`);
      const start = i;
      const rows: string[][] = [];
      while (i < lines.length && lines[i]!.startsWith('|')) {
        const text = lines[i++]!.trim();
        if (!text.endsWith('|')) fail(i - 1, 'A table row starts and ends with "|".');
        rows.push(text.slice(1, -1).split('|').map(cell => cell.trim()));
      }
      const [head, rule, ...rest] = rows;
      if (!head || !rule || !rule.every(cell => /^-+$/.test(cell))) fail(start, 'The second line of a table is the rule, such as | --- | --- |.');
      if (rest.some(row => row.length !== head!.length)) fail(start, 'Every row of a table needs the same number of cells.');
      blocks.push({ kind: 'table', head: head!, rows: rest });
    } else if (NUMBERED.test(line) || BULLET.test(line)) {
      const numbered = NUMBERED.test(line);
      const item = numbered ? NUMBERED : BULLET;
      const items: Step[] = [];
      while (i < lines.length) {
        const text = lines[i]!;
        const match = item.exec(text);
        if (match) {
          items.push({ text: match[1]!, media: [] });
        } else if (/^\s+!\[/.test(text)) {
          items[items.length - 1]!.media.push(image(i, text.trim()));
        } else if (/^\s+>/.test(text)) {
          fail(i, 'A warning is not part of a step or a note. Remove the spaces before ">", and leave an empty line before the warning.');
        } else if (/^\s+\S/.test(text)) {
          items[items.length - 1]!.text += ' ' + text.trim();
        } else if (isBlank(i)) {
          // A blank line ends the list unless the list goes on after it.
          let next = i;
          while (next < lines.length && isBlank(next)) next++;
          if (next >= lines.length || !(item.test(lines[next]!) || /^\s+!\[/.test(lines[next]!))) break;
          i = next;
          continue;
        } else {
          break;
        }
        i++;
      }
      if (inKnow) {
        if (numbered) fail(i - 1, `"## ${heading}" takes a bulleted list.`);
        know.push(...items);
      } else {
        blocks.push({ kind: 'steps', numbered, items });
      }
    } else {
      if (inKnow) fail(i, `"## ${heading}" takes a bulleted list.`);
      const parts: string[] = [];
      while (i < lines.length && lines[i]!.trim() && !/^(#|>|!\[|\||-\s|\d+\.\s)/.test(lines[i]!)) parts.push(lines[i++]!.trim());
      blocks.push({ kind: 'text', text: parts.join(' ') });
    }
  }

  const first = blocks.shift();
  if (!first || first.kind !== 'text') fail(end + 1, 'The body starts with the answer: a paragraph that answers the title.');
  if (inKnow && !know.length) fail(lines.length - 1, `"## ${heading}" has no lines.`);
  return {
    id,
    title,
    type: type!,
    tags: list('tags'),
    keywords: list('keywords'),
    related: list('related'),
    needs: list('needs'),
    ...(header.get('map') ? { map: header.get('map')! } : {}),
    draft: draft === 'true',
    answer: (first as { text: string }).text,
    blocks,
    know,
  };
}

/** A step or a note: its line, then its pictures indented under its text. */
const stepLines = (mark: string, step: Step) => [`${mark} ${step.text}`, ...step.media.map(media => ' '.repeat(mark.length + 1) + imageLine(media))];

const warningLines = (text: string) => [WARNING, `> ${text}`];

const imageLine = (media: Media) => `![${media.alt}](${media.file}${media.focus ? `#${media.focus}` : ''}${media.caption ? ` "${media.caption}"` : ''})`;

/** Writes a topic in the one form `parseTopic` reads back unchanged. */
export function formatTopic(topic: Topic, heading = KNOW_HEADING): string {
  const out: string[] = ['---', `title: ${topic.title}`, `type: ${topic.type}`, `tags: ${topic.tags.join(', ')}`];
  if (topic.keywords.length) out.push(`keywords: ${topic.keywords.join(', ')}`);
  if (topic.related.length) out.push(`related: ${topic.related.join(', ')}`);
  if (topic.needs.length) out.push(`needs: ${topic.needs.join(', ')}`);
  if (topic.map) out.push(`map: ${topic.map}`);
  if (topic.draft) out.push('draft: true');
  out.push('---', '', topic.answer);
  for (const block of topic.blocks) {
    out.push('');
    if (block.kind === 'text') {
      out.push(block.text);
    } else if (block.kind === 'media') {
      out.push(...block.items.map(imageLine));
    } else if (block.kind === 'warning') {
      out.push(...warningLines(block.text));
    } else if (block.kind === 'table') {
      const row = (cells: string[]) => `| ${cells.join(' | ')} |`;
      out.push(row(block.head), row(block.head.map(() => '---')), ...block.rows.map(row));
    } else {
      block.items.forEach((step, index) => out.push(...stepLines(block.numbered ? `${index + 1}.` : '-', step)));
    }
  }
  if (topic.know.length) out.push('', `## ${heading}`);
  topic.know.forEach((note, index) => {
    // A warning stands apart from the list. Notes that follow each other are one list.
    if (note.warning || index === 0 || topic.know[index - 1]!.warning) out.push('');
    out.push(...(note.warning ? warningLines(note.text) : stepLines('-', note)));
  });
  return out.join('\n') + '\n';
}
