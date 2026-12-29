// What the parts of the browser script share: the page's base path, its words and the Contact Us address.

export const base = document.body.dataset.base ?? '/';

/** Where the files every language shares are: pictures, styles and this script. */
export const root = document.body.dataset.root ?? base;

export const byId = <T extends HTMLElement>(id: string) => document.getElementById(id) as T | null;

/** The words the script shows or reads out, written into the page by the build. */
export const words = JSON.parse(document.body.dataset.words ?? '{}') as Record<string, string>;

/** Reads a value the app passed in the address, such as ?app=…, and keeps it for the visit. */
function fromApp(name: string): string | null {
  try {
    const value = new URLSearchParams(location.search).get(name);
    if (value) sessionStorage.setItem(`help-${name}`, value);
    return value ?? sessionStorage.getItem(`help-${name}`);
  } catch {
    return null;
  }
}

/**
 * The address of the Contact Us form. The app fills one field of that form with its version, device and iOS
 * version. A web page cannot know those, so the app passes them as ?app=…, and the form then opens with them.
 */
export function contactUrl(): string {
  const { contact = '', contactField = '' } = document.body.dataset;
  const details = fromApp('app');
  return details && contactField ? `${contact}?${contactField}=${encodeURIComponent(details)}` : contact;
}
