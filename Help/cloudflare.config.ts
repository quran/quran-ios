// How the built site is hosted: a Cloudflare Worker that serves the files in dist/ and runs no code.
//
//   bun run build && bun run deploy:check     checks this file and the built files; uploads nothing
//   bun run deploy                            uploads dist/ and makes it live
//
// The account is not named here. A deploy takes it from CLOUDFLARE_ACCOUNT_ID, or from the account you signed in to
// with `cf auth login`. The `cf` tool reads this file with Node.js, not Bun.

import { defineConfig } from 'cf/config';
import site from './content/site.json' with { type: 'json' };

// HELP_URL builds and deploys the site for another address, such as a temporary workers.dev one. Set it for
// `bun run build` and for `bun run deploy` alike.
const address = new URL(process.env.HELP_URL || site.url);
// A workers.dev address belongs to the account the Worker is deployed to. It needs no hostname of its own.
const workersDev = address.hostname.endsWith('.workers.dev');

export default defineConfig({
  worker: {
    name: 'quran-ios-help',
    compatibilityDate: '2026-12-28',
    assets: {
      // dist mirrors the addresses: dist/help/index.html is /help/ and dist/help/sign-in.html is /help/sign-in.
      // The host sends the other spelling of each (/help, /help/sign-in/) to the right one. dist/_redirects sends
      // / to the help center, and dist/robots.txt and dist/favicon.ico are served at the top of the hostname.
      htmlHandling: 'auto-trailing-slash',
      // A path with no page gets the nearest 404.html: dist/help/404.html, or dist/404.html.
      notFoundHandling: '404-page',
    },
    // The site's own hostname: the first deploy creates its DNS record and its certificate. A temporary address
    // is the Worker's own workers.dev address.
    // With HELP_URL the Worker also keeps its workers.dev address.
    ...(workersDev ? { workersDev: true } : { domains: [address.hostname], workersDev: !!process.env.HELP_URL }),
  },
});
