// Serves the built site on this computer, at the same addresses the host serves it.
//
//   bun run build && bun run preview [--port 4173]
//
// It follows the host's rules: a folder's page has a slash at the end (/help/), any other page has none
// (/help/sign-in), and the other spelling of either is sent to the right one. / goes to the help center.
// It also sends the headers the host sends: its own for every file, and those of dist/_headers.

import { existsSync, readFileSync, statSync } from 'node:fs';
import { join, normalize } from 'node:path';
import { HELP_DIR, loadContent } from './content.ts';
import { headersFor, parseHeaders } from './headers.ts';

const dist = join(HELP_DIR, 'dist');
const base = new URL(loadContent().site.url).pathname;
const port = Number(process.argv[process.argv.indexOf('--port') + 1]) || 4173;

const isFile = (path: string) => existsSync(path) && statSync(path).isFile();
const isFolder = (path: string) => existsSync(path) && statSync(path).isDirectory();

/** What the host sends with a file when no rule says otherwise: keep it, and ask before each use. */
const HOST_CACHE = 'public, max-age=0, must-revalidate';
const rules = isFile(join(dist, '_headers')) ? parseHeaders(readFileSync(join(dist, '_headers'), 'utf8')) : [];
/** The headers for an address: the host's own, then the rules', which take their place. */
const headersOf = (request: Request) => ({ 'Cache-Control': HOST_CACHE, ...headersFor(rules, decodeURIComponent(new URL(request.url).pathname)) });

/** A file, or the part of it a browser asked for. A browser asks for part of a clip when the reader drags along its line. */
function send(file: string, request: Request, status = 200): Response {
  const size = statSync(file).size;
  const range = /^bytes=(\d*)-(\d*)$/.exec(request.headers.get('range') ?? '');
  if (status !== 200 || !range || (!range[1] && !range[2])) return new Response(Bun.file(file), { status, headers: { ...headersOf(request), 'Accept-Ranges': 'bytes' } });
  const start = range[1] ? Number(range[1]) : Math.max(0, size - Number(range[2]));
  const end = range[1] && range[2] ? Math.min(Number(range[2]), size - 1) : size - 1;
  if (start > end) return new Response(null, { status: 416, headers: { 'Content-Range': `bytes */${size}` } });
  return new Response(Bun.file(file).slice(start, end + 1), { status: 206, headers: { ...headersOf(request), 'Accept-Ranges': 'bytes', 'Content-Range': `bytes ${start}-${end}/${size}`, 'Content-Type': Bun.file(file).type } });
}

Bun.serve({
  port,
  fetch(request) {
    const url = new URL(request.url);
    const path = decodeURIComponent(url.pathname);
    const to = (where: string, status: number) => Response.redirect(where + url.search, status);
    // The one rule in dist/_redirects.
    if (path === '/' && base !== '/') return to(base, 302);
    const file = join(dist, normalize(path));
    // The host reads _headers and does not serve it.
    if (!file.startsWith(dist) || path === '/_headers') return new Response('Not found', { status: 404 });
    const bare = path.replace(/\/$/, '');
    if (isFolder(file) && isFile(join(file, 'index.html'))) return path.endsWith('/') ? send(join(file, 'index.html'), request) : to(`${path}/`, 307);
    if (path.endsWith('.html') && isFile(file)) return to(path.slice(0, -5), 307);
    if (isFile(file)) return send(file, request);
    if (isFile(`${join(dist, normalize(bare))}.html`)) return path.endsWith('/') ? to(bare, 307) : send(`${join(dist, normalize(bare))}.html`, request);
    // An address with no page gets the nearest page for that, looking up from its folder: a language's own,
    // then the help center's, then the one at the top.
    for (let folder = normalize(path).replace(/\/[^/]*$/, ''); ; folder = folder.replace(/\/[^/]*$/, '')) {
      const missing = join(dist, folder, '404.html');
      if (isFile(missing)) return send(missing, request, 404);
      if (!folder) return new Response('Not found', { status: 404 });
    }
  },
});
console.log(`Help center at http://localhost:${port}${base}`);
