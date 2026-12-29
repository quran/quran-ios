// Lists the bold labels in the help topics that the app's English strings do not contain.
//
//   bun run labels
//
// Bold in a topic means "the exact words on the screen", so a label the app no longer has is a topic that went
// stale: the command fails when it finds one. Labels that belong to iOS or to the Contact Us form, and values
// the app builds from parts, are listed in content/labels-other.txt and are skipped.

import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { HELP_DIR, loadContent, topicText } from './content.ts';
import { labels } from './inline.ts';

const STRINGS_DIR = join(HELP_DIR, '../Core/Localization/Sources/Resources/en.lproj');
const OTHER = join(HELP_DIR, 'content/labels-other.txt');

/** Makes a label and an app string comparable: one kind of quote, one kind of dots, no end punctuation. */
const norm = (text: string) =>
  text
    .replace(/[’‘]/g, "'")
    .replace(/[“”]/g, '"')
    .replace(/…/g, '...')
    .replace(/\\n/g, ' ')
    .replace(/\s+/g, ' ')
    .replace(/[.:]$/, '')
    .trim()
    .toLowerCase();

function appStrings(): { exact: Set<string>; patterns: RegExp[] } {
  const exact = new Set<string>();
  const patterns: RegExp[] = [];
  const take = (value: string) => {
    const text = norm(value.replace(/\\"/g, '"'));
    if (!/%[\d$]*[@dlu]/.test(text)) return void exact.add(text);
    const pattern = text.split(/%[\d$]*(?:@|l?[du])/).map(part => part.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('.+');
    // A string that is little more than a placeholder would match any label.
    if (pattern.replace(/\.\+/g, '').length >= 4) patterns.push(new RegExp(`^${pattern}$`));
  };
  for (const file of readdirSync(STRINGS_DIR)) {
    const source = readFileSync(join(STRINGS_DIR, file), 'utf8');
    if (file.endsWith('.strings')) for (const match of source.matchAll(/^"(?:[^"\\]|\\.)*"\s*=\s*"((?:[^"\\]|\\.)*)";/gm)) take(match[1]!);
    if (file.endsWith('.stringsdict')) for (const match of source.matchAll(/<string>([^<]*)<\/string>/g)) take(match[1]!);
  }
  return { exact, patterns };
}

const content = loadContent();
const app = appStrings();
const other = new Set(existsSync(OTHER) ? readFileSync(OTHER, 'utf8').split('\n').filter(line => line && !line.startsWith('#')).map(norm) : []);
const unknown = new Map<string, Set<string>>();
let total = 0;
// A screen map's "does" lines are topic text too: a topic that draws the map shows them.
const sources = [...content.topics.map(topic => ({ id: topic.id, texts: topicText(topic) })), ...content.site.maps.map(map => ({ id: `site.json map "${map.id}"`, texts: map.spots.map(spot => spot.does ?? '') }))];
for (const topic of sources) {
  for (const text of topic.texts) {
    // "Settings › Translations" names two labels.
    for (const label of labels(text).flatMap(label => label.split(' › '))) {
      total++;
      const key = norm(label);
      if (app.exact.has(key) || other.has(key) || app.patterns.some(pattern => pattern.test(key))) continue;
      if (!unknown.has(label)) unknown.set(label, new Set());
      unknown.get(label)!.add(topic.id);
    }
  }
}
console.log(`${total} bold labels in ${content.topics.length} topics. ${unknown.size} are not in the app's English strings or in content/labels-other.txt${unknown.size ? ':' : '.'}`);
for (const [label, topics] of [...unknown].sort(([a], [b]) => a.localeCompare(b))) console.log(`  ${label}  (${[...topics].join(', ')})`);
if (unknown.size) process.exit(1);
