// Checks the topics of a translation, one or a few at a time, while they are being written.
//
//   bun run translation ar                 every topic of content/ar
//   bun run translation ar sign-in notes   only these
//
// It says where a topic cannot be read, is not written in the one form the tools write, or no longer matches its
// English topic in anything but the words. `bun run labels` then checks the bold labels against the app's strings.

import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { HELP_DIR, checkTranslation, loadContent } from './content.ts';
import { formatTopic, parseTopic } from './topic.ts';

const [code, ...only] = process.argv.slice(2);
if (!code || !existsSync(join(HELP_DIR, 'content', code, 'site.json'))) {
  console.error('Usage: bun run translation <language code> [topic ids]. The language needs content/<code>/site.json.');
  process.exit(1);
}
const english = loadContent();
const heading = (JSON.parse(readFileSync(join(HELP_DIR, 'content', code, 'site.json'), 'utf8')) as { strings?: { know?: string } }).strings?.know;
const ids = only.length ? only : [...english.byId.keys()];
const problems: string[] = [];
// Each file on its own first, so one that cannot be read does not hide the others.
for (const id of ids) {
  const path = join(HELP_DIR, 'content', code, 'topics', `${id}.md`);
  if (!existsSync(path)) continue;
  const source = readFileSync(path, 'utf8');
  try {
    if (formatTopic(parseTopic(id, source, heading), heading) !== source) problems.push(`${code}/topics/${id}.md is not in the form the tools write. Compare it with: bun -e "…formatTopic(parseTopic(…))", or fix spacing: one empty line between blocks, pictures indented under their step, no trailing spaces.`);
  } catch (error) {
    problems.push(`${code}/topics/${(error as Error).message}`);
  }
}
if (!problems.length) problems.push(...checkTranslation(english, loadContent(HELP_DIR, code)).filter(problem => ids.some(id => problem.includes(`/${id}.md`)) || (!only.length && problem.includes('site.json'))));
console.log(problems.length ? problems.join('\n') : `No problems in ${ids.length} topics.`);
if (problems.length) process.exit(1);
