// The parts of a page around its text: the share button, the Contact Us links, the app icon and light or dark.

import { base, byId, contactUrl, words } from './dom.ts';

// ---- Share or copy the page's link. On a phone the button opens the share sheet; elsewhere it copies.
const copy = byId<HTMLButtonElement>('copy');
const label = copy?.querySelector('span');
if (copy && label) {
  const text = label.textContent ?? '';
  // The address of this page where the reader has it open, without what the app added to it (?icon=, ?theme=).
  const url = location.origin + location.pathname;
  const shares = typeof navigator.share === 'function' && matchMedia('(pointer: coarse)').matches;
  if (shares) {
    copy.classList.add('share');
    label.textContent = words.share ?? text;
  }
  const say = (message: string | undefined, done: boolean) => {
    label.textContent = message ?? text;
    copy.classList.add('say');
    copy.classList.toggle('done', done);
    setTimeout(() => {
      label.textContent = text;
      copy.classList.remove('say', 'done');
    }, 1800);
  };
  copy.addEventListener('click', async () => {
    if (shares) {
      // The reader may close the share sheet without choosing; that is not an error.
      await navigator.share({ title: document.title, url }).catch(() => {});
      return;
    }
    try {
      await navigator.clipboard.writeText(url);
      say(words.copied, true);
    } catch {
      say(words.copyFail, false);
    }
  });
}

// ---- Links to the Contact Us form carry the app's details when the app passed them.
const contact = document.body.dataset.contact;
if (contact) for (const link of document.querySelectorAll<HTMLAnchorElement>('a')) if (link.href.startsWith(contact)) link.href = contactUrl();

// ---- The app icon in the top bar. The app names its icon with ?icon=<id>; the page's colors follow in CSS.
const appIcon = byId<HTMLImageElement>('appIcon');
const chosen = document.documentElement.dataset.icon;
if (appIcon && chosen) {
  const icons = JSON.parse(appIcon.dataset.icons ?? '{}') as Record<string, string>;
  if (Object.hasOwn(icons, chosen)) appIcon.src = `${base}img/${icons[chosen]}`;
}

// ---- Light and dark. The footer switch sets the look and remembers it on this device; Auto follows the device.
const looks = document.querySelectorAll<HTMLButtonElement>('[data-look]');
const showLook = (look: string) => {
  for (const button of looks) button.setAttribute('aria-pressed', String(button.dataset.look === look));
  // The browser's own bars take the page color: the chosen look's, or with Auto the device's.
  const { barLight = '', barDark = '' } = document.body.dataset;
  const bars = document.querySelectorAll<HTMLMetaElement>('meta[name="theme-color"]');
  bars.forEach((bar, index) => (bar.content = look === 'light' ? barLight : look === 'dark' ? barDark : index ? barDark : barLight));
};
showLook(document.documentElement.dataset.theme ?? 'auto');
for (const button of looks) {
  button.addEventListener('click', () => {
    const look = button.dataset.look ?? 'auto';
    if (look === 'auto') delete document.documentElement.dataset.theme;
    else document.documentElement.dataset.theme = look;
    showLook(look);
    try {
      localStorage.setItem('help-theme', look);
      sessionStorage.setItem('help-theme', look);
    } catch {
      // Storage is off in some private windows; the look still applies to this page.
    }
  });
}
