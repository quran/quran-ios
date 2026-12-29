// Builds the help center into a folder of static files.
//
//   bun run build [--out dist] [--base /help/] [--skip-media]
//
// --base is the path the site is served under; it defaults to the path of "url" in content/site.json.
// The folder mirrors the addresses: with the base /help/, the home page is help/index.html and a topic is
// help/<id>.html, which the host serves as /help/<id>. Beside that folder are the files that belong to the whole
// hostname: robots.txt, favicon.ico, a page for addresses that do not exist, and the rule that sends / to the base.
// --skip-media builds the pages without copying pictures, for checks on a machine that has not pulled them.

import { copyFileSync, cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { HELP_DIR, checkContent, loadContent, usedMedia } from './content.ts';
import { MEDIA_DIR, missingMedia } from './media.ts';
import { homePage, notFoundPage, searchData, siteMap, themeCss, topicPage, type Build } from './render.ts';

function option(name: string): string | undefined {
  const at = process.argv.indexOf(name);
  return at < 0 ? undefined : process.argv[at + 1];
}

export async function build(out: string, base: string | undefined, skipMedia: boolean): Promise<void> {
  const content = loadContent();
  const problems = checkContent(content);
  if (problems.length) throw new Error(`The content has ${problems.length} problems:\n  ${problems.join('\n  ')}`);

  const site: Build = { content, base: base ?? new URL(content.site.url).pathname };
  if (!site.base.startsWith('/') || !site.base.endsWith('/')) throw new Error('--base starts and ends with a slash, such as /help/.');

  const used = [...usedMedia(content)].sort();
  if (!skipMedia) {
    const missing = missingMedia(content.media, used);
    if (missing.length) throw new Error(`${missing.length} pictures are not in Help/.media, such as ${missing[0]}. Run: bun run media pull`);
  }

  rmSync(out, { recursive: true, force: true });
  // Where the pages go: the base path inside the output folder.
  const pages = join(out, site.base);
  mkdirSync(join(pages, 'assets'), { recursive: true });
  const writeTo = (folder: string) => (path: string, text: string) => {
    mkdirSync(join(folder, path, '..'), { recursive: true });
    writeFileSync(join(folder, path), text);
  };
  const write = writeTo(pages);
  const writeRoot = writeTo(out);

  write('index.html', homePage(site));
  write('404.html', notFoundPage(site));
  for (const topic of content.topics) write(`${topic.id}.html`, topicPage(site, topic));
  write('sitemap.xml', siteMap(site));
  // The icons, the picture a shared link shows, and the font: small files that live in git, in Help/static.
  cpSync(join(HELP_DIR, 'static'), join(pages, 'assets'), { recursive: true });

  // For the whole hostname. Browsers and search engines ask for these at the top, whatever the base is.
  // At a temporary address every search engine is asked to stay out.
  writeRoot('robots.txt', content.site.temporary ? 'User-agent: *\nDisallow: /\n' : `User-agent: *\nAllow: /\n\nSitemap: ${content.site.url}sitemap.xml\n`);
  copyFileSync(join(HELP_DIR, 'static/favicon.ico'), join(out, 'favicon.ico'));
  if (site.base !== '/') {
    writeRoot('404.html', notFoundPage(site));
    writeRoot('_redirects', `/ ${site.base} 302\n`);
  }
  write('assets/styles.css', readFileSync(join(HELP_DIR, 'src/styles.css'), 'utf8') + '\n/* App icon themes, from content/themes.json. */\n' + themeCss(content.themes) + '\n');
  write('assets/search.json', JSON.stringify(searchData(site)));

  const script = await Bun.build({ entrypoints: [join(HELP_DIR, 'src/client/app.ts')], outdir: join(pages, 'assets'), naming: 'app.js', target: 'browser', minify: true });
  if (!script.success) throw new Error(`The browser script did not build:\n${script.logs.join('\n')}`);

  if (!skipMedia) {
    mkdirSync(join(pages, 'img'), { recursive: true });
    for (const name of used) copyFileSync(join(MEDIA_DIR, name), join(pages, 'img', name));
  }
  const megabytes = (used.reduce((sum, name) => sum + content.media.files[name]!.bytes, 0) / 1e6).toFixed(1);
  console.log(`Built ${content.topics.length} topics into ${out}, served under ${site.base}. ${skipMedia ? `Skipped ${used.length} pictures` : `Copied ${used.length} pictures`} (${megabytes} MB).`);
}

if (import.meta.main) {
  try {
    await build(option('--out') ?? join(HELP_DIR, 'dist'), option('--base'), process.argv.includes('--skip-media'));
  } catch (error) {
    console.error((error as Error).message);
    process.exit(1);
  }
}
