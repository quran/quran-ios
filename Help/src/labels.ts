// Lists the bold labels in the help topics that the app's English strings do not contain.
//
//   bun run labels
//
// Bold in a topic means "the exact words on the screen", so a label the app no longer has is a topic that went
// stale: the command fails when it finds one. Labels that belong to iOS or to the Contact Us form, and values
// the app builds from parts, are listed in content/labels-other.txt and are skipped.

import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { BASE_LANGUAGE, HELP_DIR, languages, loadContent, topicText } from './content.ts';
import { labels } from './inline.ts';

const STRINGS_ROOT = join(HELP_DIR, '../Core/Localization/Sources/Resources');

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

/** The app's strings in one language, by key. */
function stringsOf(code: string): Map<string, string> {
  const dir = join(STRINGS_ROOT, `${code}.lproj`);
  const strings = new Map<string, string>();
  for (const file of readdirSync(dir)) {
    if (!file.endsWith('.strings')) continue;
    for (const match of readFileSync(join(dir, file), 'utf8').matchAll(/^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";/gm)) strings.set(match[1]!, match[2]!.replace(/\\"/g, '"'));
  }
  return strings;
}

function appStrings(code: string): { exact: Set<string>; patterns: RegExp[] } {
  const exact = new Set<string>();
  const patterns: RegExp[] = [];
  const take = (value: string) => {
    const text = norm(value);
    if (!/%[\d$]*(?:@|l{0,2}[diu])/.test(text)) return void exact.add(text);
    const pattern = text.split(/%[\d$]*(?:@|l{0,2}[diu])/).map(part => part.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('.+');
    // A string that is little more than a placeholder would match any label.
    if (pattern.replace(/\.\+/g, '').length >= 4) patterns.push(new RegExp(`^${pattern}$`));
  };
  for (const value of stringsOf(code).values()) take(value);
  const dir = join(STRINGS_ROOT, `${code}.lproj`);
  for (const file of readdirSync(dir)) if (file.endsWith('.stringsdict')) for (const match of readFileSync(join(dir, file), 'utf8').matchAll(/<string>([^<]*)<\/string>/g)) take(match[1]!);
  return { exact, patterns };
}

/** Labels that are on a screen but not in the app's strings: iPhone's own, the Contact Us form, values built from parts. */
function otherLabels(code: string): Set<string> {
  const file = code === BASE_LANGUAGE ? join(HELP_DIR, 'content/labels-other.txt') : join(HELP_DIR, 'content', code, 'labels-other.txt');
  return new Set(existsSync(file) ? readFileSync(file, 'utf8').split('\n').filter(line => line && !line.startsWith('#')).map(norm) : []);
}

// bun run labels -- --terms ar [topic]: for a translator, each bold label of the English topics with the app's
// own words for it in that language. A label with no line here is not one of the app's strings.
const termsAt = process.argv.indexOf('--terms');
if (termsAt >= 0) {
  const code = process.argv[termsAt + 1] ?? '';
  const only = process.argv[termsAt + 2];
  const english = stringsOf(BASE_LANGUAGE);
  const theirs = stringsOf(code);
  const byText = new Map<string, string[]>();
  for (const [key, value] of english) byText.set(norm(value), [...(byText.get(norm(value)) ?? []), key]);
  const content = loadContent();
  for (const topic of content.topics) {
    if (only && topic.id !== only) continue;
    const seen = new Set<string>();
    console.log(`\n${topic.id}`);
    for (const label of topicText(topic).flatMap(text => labels(text).flatMap(part => part.split(' › ')))) {
      if (seen.has(label)) continue;
      seen.add(label);
      const keys = byText.get(norm(label)) ?? [];
      const values = [...new Set(keys.map(key => theirs.get(key)).filter(Boolean))];
      console.log(`  ${label}  =  ${values.length ? values.join('  |  ') : '(not an app string: see labels-other.txt)'}`);
    }
  }
  process.exit(0);
}

let failed = false;
for (const code of languages()) {
  const content = loadContent(HELP_DIR, code);
  const app = appStrings(code);
  const other = otherLabels(code);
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
  const where = code === BASE_LANGUAGE ? 'content/labels-other.txt' : `content/${code}/labels-other.txt`;
  console.log(`${content.lang.name}: ${total} bold labels in ${content.topics.length} topics. ${unknown.size} are not in the app's ${content.lang.name} strings or in ${where}${unknown.size ? ':' : '.'}`);
  for (const [label, topics] of [...unknown].sort(([a], [b]) => a.localeCompare(b))) console.log(`  ${label}  (${[...topics].join(', ')})`);
  if (unknown.size) failed = true;
}
if (failed) process.exit(1);
