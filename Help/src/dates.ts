// When each page was last changed, read from git: the date of the newest commit that touched the page's own file.
//
// A page shows the date, and search engines get it in the page data and in sitemap.xml. A date has to be true to
// be of use: a search engine that sees every page change on every build stops reading the dates. So where git
// cannot say, there is no date. That is a file that was never committed, a folder that is not a git repository,
// and a shallow clone, where the one commit git has seems to have written every file.

import { spawnSync } from 'node:child_process';
import { BASE_LANGUAGE, type Content } from './content.ts';

/** The later of two dates as git writes them, such as 2026-12-29T10:00:00+02:00. Either can be missing. */
const later = (a: string | undefined, b: string | undefined) => (!a || (b && Date.parse(b) > Date.parse(a)) ? b : a);

/**
 * Reads the output of `git log --format=@%cI --name-only`: a line with @ and a commit's date, then the files that
 * commit touched. Returns the newest date for each file.
 */
export function parseLog(log: string): Map<string, string> {
  const dates = new Map<string, string>();
  let date = '';
  for (const line of log.split('\n')) {
    if (line.startsWith('@')) date = line.slice(1).trim();
    else if (line && date) dates.set(line, later(dates.get(line), date)!);
  }
  return dates;
}

/**
 * The date each file under `dir`/content was last committed, by its path from `dir`, such as
 * content/topics/sign-in.md. Empty where git has no history to read.
 */
export function fileDates(dir: string): Map<string, string> {
  const git = (...args: string[]) => spawnSync('git', ['-C', dir, ...args], { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  const shallow = git('rev-parse', '--is-shallow-repository');
  if (shallow.status !== 0 || shallow.stdout.trim() !== 'false') return new Map();
  // --no-renames: git then compares file names only and never needs a file's contents, so this also works in a
  // clone that left the contents out (filter: blob:none), which is what CI makes.
  const log = git('-c', 'core.quotepath=off', 'log', '--format=@%cI', '--name-only', '--no-renames', '--relative', '--', 'content');
  return log.status === 0 ? parseLog(log.stdout) : new Map();
}

/**
 * The content with the date of each of its pages. A topic's date is its own file's. The home page lists every
 * topic, so its date is the newest of its topics' and of the site's own words.
 */
export function withDates(content: Content, dates: Map<string, string>): Content {
  const folder = content.lang.code === BASE_LANGUAGE ? 'content/' : `content/${content.lang.code}/`;
  const updated = new Map<string, string>();
  let home = later(dates.get('content/site.json'), dates.get(`${folder}site.json`));
  for (const topic of content.topics) {
    const date = dates.get(`${folder}topics/${topic.id}.md`);
    if (date) updated.set(topic.id, date);
    home = later(home, date);
  }
  if (home) updated.set('', home);
  return { ...content, updated };
}
