// The headers the host adds to some addresses, as a _headers file at the top of the built folder. The host,
// Cloudflare Workers static assets, reads that file and does not serve it.
// https://developers.cloudflare.com/workers/static-assets/headers/
//
// Without a rule, the host sends every file with "Cache-Control: public, max-age=0, must-revalidate": a browser
// keeps the file and asks the host whether it changed before each use. That stays right for the pages, search.json,
// the stylesheet and the script, whose addresses stay the same when their contents change.

export interface HeaderRule {
  /** A path from the top of the hostname. One * stands for any characters. */
  path: string;
  headers: Record<string, string>;
}

/**
 * A browser may keep the file for a year and never ask again. Only for the pictures, the clips and the fonts,
 * which are never changed in place: a changed file gets a new name (Help/README.md, "Pictures and clips"). As a
 * second safeguard the pages name each with ?v= and the start of the file's checksum.
 */
export const KEEP = 'public, max-age=31536000, immutable';

/**
 * The rules for a site served under `root`, such as /help/, whose languages have their pages under `bases`, such
 * as /help/ and /help/ar/. A rule's own header takes the place of the host's.
 */
export function headerRules(root: string, bases: string[]): HeaderRule[] {
  return [
    { path: `${root}img/*`, headers: { 'Cache-Control': KEEP } },
    // Not the font's license, which sits in the same folder under a name that never changes.
    { path: `${root}assets/fonts/*.woff2`, headers: { 'Cache-Control': KEEP } },
    // search.json holds every topic's text a second time, for the site's own search. A search engine should list
    // the pages, not this file.
    ...bases.map(base => ({ path: `${base}search.json`, headers: { 'X-Robots-Tag': 'noindex' } })),
  ];
}

/** The rules as the text of a _headers file. */
export function headersFile(rules: HeaderRule[]): string {
  const blocks = rules.map(rule => `${rule.path}\n${Object.entries(rule.headers).map(([name, value]) => `  ${name}: ${value}`).join('\n')}\n`);
  return `# Written by the build: see Help/src/headers.ts.\n${blocks.join('')}`;
}

/** Reads a _headers file. Only what the build writes: paths, one * in a path, and headers to set. */
export function parseHeaders(text: string): HeaderRule[] {
  const rules: HeaderRule[] = [];
  for (const line of text.split('\n')) {
    if (!line.trim() || line.trimStart().startsWith('#')) continue;
    const pair = /^\s+([^:\s]+):\s*(.*)$/.exec(line);
    if (pair && rules.length) rules.at(-1)!.headers[pair[1]!] = pair[2]!.trim();
    else if (!pair) rules.push({ path: line.trim(), headers: {} });
  }
  return rules;
}

/** The headers the rules add to a path, such as /help/img/sign-in-1.jpg. The preview uses this to answer as the host does. */
export function headersFor(rules: HeaderRule[], path: string): Record<string, string> {
  const found: Record<string, string> = {};
  for (const rule of rules) {
    const pattern = new RegExp(`^${rule.path.split('*').map(part => part.replace(/[.*+?^${}()|[\]\\/-]/g, '\\$&')).join('.*')}$`);
    if (!pattern.test(path)) continue;
    // As the host does: a header set by two rules has both values, with a comma between them.
    for (const [name, value] of Object.entries(rule.headers)) found[name] = found[name] ? `${found[name]}, ${value}` : value;
  }
  return found;
}
