// Builds the help center into a folder of static files.
//
//   bun run build [--out dist] [--base /help/] [--skip-media]
//
// Each page's date comes from git: the last commit that touched the topic's file. See dates.ts.
//
// --base is the path the site is served under; it defaults to the path of "url" in content/site.json.
// The folder mirrors the addresses: with the base /help/, the home page is help/index.html and a topic is
// help/<id>.html, which the host serves as /help/<id>. Beside that folder are the files that belong to the whole
// hostname: robots.txt, favicon.ico, a page for addresses that do not exist, the rule that sends / to the base, and
// _headers, which tells the host what a browser may keep and what a search engine should not list (headers.ts), and
// the IndexNow key file (indexnow.ts).
// --skip-media builds the pages without copying pictures, for checks on a machine that has not pulled them.

import { createHash } from 'node:crypto';
import { copyFileSync, cpSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileDates, withDates } from './dates.ts';
import { headerRules, headersFile } from './headers.ts';
import { keyFile } from './indexnow.ts';
import { HELP_DIR, checkContent, checkTranslation, languages, loadContent, usedMedia, type Content } from './content.ts';
import { MEDIA_DIR, missingMedia } from './media.ts';
import { homePage, notFoundPage, searchData, siteMap, themeCss, topicPage, type Build } from './render.ts';

function option(name: string): string | undefined {
  const at = process.argv.indexOf(name);
  return at < 0 ? undefined : process.argv[at + 1];
}

/** `dates` is when each content file last changed, by its path from Help/. Without it, git is asked. */
export async function build(out: string, base: string | undefined, skipMedia: boolean, dates = fileDates(HELP_DIR)): Promise<void> {
  const contents = languages().map(code => withDates(loadContent(HELP_DIR, code), dates));
  const english = contents[0]!;
  const problems = [...contents.flatMap(content => checkContent(content).map(problem => (content === english ? problem : `${content.lang.code}/${problem}`))), ...contents.slice(1).flatMap(content => checkTranslation(english, content))];
  if (problems.length) throw new Error(`The content has ${problems.length} problems:\n  ${problems.join('\n  ')}`);

  // The path the site is served under. Every language shares the files in it; a translation's pages are in a folder of their own.
  const root = base ?? new URL(english.site.url).pathname;
  if (!root.startsWith('/') || !root.endsWith('/')) throw new Error('--base starts and ends with a slash, such as /help/.');
  const pathOf = (content: Content) => (content === english ? root : `${root}${content.lang.code}/`);
  const shown = contents.map(content => ({ code: content.lang.code, name: content.lang.name, url: content.url, base: pathOf(content) }));
  // A font's address carries the start of its checksum, as a picture's does, so a browser can keep it for a year.
  const fontsDir = join(HELP_DIR, 'static/fonts');
  const fonts = Object.fromEntries(readdirSync(fontsDir).filter(name => name.endsWith('.woff2')).map(name => [name, `${name}?v=${createHash('sha256').update(readFileSync(join(fontsDir, name))).digest('hex').slice(0, 8)}`]));
  const sites: Build[] = contents.map(content => ({ content, base: pathOf(content), root, languages: shown, fonts }));

  const used = [...new Set(contents.flatMap(content => [...usedMedia(content)]))].sort();
  if (!skipMedia) {
    const missing = missingMedia(english.media, used);
    if (missing.length) throw new Error(`${missing.length} pictures are not in Help/.media, such as ${missing[0]}. Run: bun run media pull`);
  }

  rmSync(out, { recursive: true, force: true });
  // Where the shared files go: the base path inside the output folder.
  const shared = join(out, root);
  mkdirSync(join(shared, 'assets'), { recursive: true });
  const writeTo = (folder: string) => (path: string, text: string) => {
    mkdirSync(join(folder, path, '..'), { recursive: true });
    writeFileSync(join(folder, path), text);
  };
  const writeRoot = writeTo(out);

  for (const site of sites) {
    const write = writeTo(join(out, site.base));
    write('index.html', homePage(site));
    write('404.html', notFoundPage(site));
    for (const topic of site.content.topics) write(`${topic.id}.html`, topicPage(site, topic));
    write('search.json', JSON.stringify(searchData(site)));
  }
  const write = writeTo(shared);
  write('sitemap.xml', siteMap(contents));
  // The icons, the picture a shared link shows, and the font: small files that live in git, in Help/static.
  cpSync(join(HELP_DIR, 'static'), join(shared, 'assets'), { recursive: true });

  // For the whole hostname. Browsers and search engines ask for these at the top, whatever the base is.
  // At a temporary address every search engine is asked to stay out.
  writeRoot('robots.txt', english.site.temporary ? 'User-agent: *\nDisallow: /\n' : `User-agent: *\nAllow: /\n\nSitemap: ${english.site.url}sitemap.xml\n`);
  copyFileSync(join(HELP_DIR, 'static/favicon.ico'), join(out, 'favicon.ico'));
  // The IndexNow key file, which lets a search engine check that a list of changed pages comes from this site.
  // Not at a temporary address: nothing is sent to search engines from there.
  if (english.site.indexNowKey && !english.site.temporary) writeRoot(keyFile(english.site), english.site.indexNowKey);
  writeRoot('_headers', headersFile(headerRules(root, sites.map(site => site.base))));
  if (root !== '/') {
    writeRoot('404.html', notFoundPage(sites[0]!));
    writeRoot('_redirects', `/ ${root} 302\n`);
  }
  const styles = readFileSync(join(HELP_DIR, 'src/styles.css'), 'utf8').replace(/url\(fonts\/([^)]+)\)/g, (whole, name: string) => (fonts[name] ? `url(fonts/${fonts[name]})` : whole));
  write('assets/styles.css', styles + '\n/* App icon themes, from content/themes.json. */\n' + themeCss(english.themes) + '\n');

  const script = await Bun.build({ entrypoints: [join(HELP_DIR, 'src/client/app.ts')], outdir: join(shared, 'assets'), naming: 'app.js', target: 'browser', minify: true });
  if (!script.success) throw new Error(`The browser script did not build:\n${script.logs.join('\n')}`);

  if (!skipMedia) {
    mkdirSync(join(shared, 'img'), { recursive: true });
    for (const name of used) copyFileSync(join(MEDIA_DIR, name), join(shared, 'img', name));
  }
  const megabytes = (used.reduce((sum, name) => sum + english.media.files[name]!.bytes, 0) / 1e6).toFixed(1);
  const count = contents.map(content => `${content.topics.length} ${content.lang.name}`).join(' and ');
  console.log(`Built ${count} topics into ${out}, served under ${root}. ${skipMedia ? `Skipped ${used.length} pictures` : `Copied ${used.length} pictures`} (${megabytes} MB).`);
  const all = contents.reduce((sum, content) => sum + content.topics.length, 0);
  const dated = contents.reduce((sum, content) => sum + content.topics.filter(topic => content.updated?.has(topic.id)).length, 0);
  if (dated < all) console.log(`${all - dated} of ${all} topics show no date: git has no history for their files here${dated ? '' : ', as in a shallow clone'}.`);
}

if (import.meta.main) {
  try {
    await build(option('--out') ?? join(HELP_DIR, 'dist'), option('--base'), process.argv.includes('--skip-media'));
  } catch (error) {
    console.error((error as Error).message);
    process.exit(1);
  }
}
