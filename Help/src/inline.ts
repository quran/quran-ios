// The few marks a sentence in a topic can carry.
//
//   **Sync now**                        the exact words on a button or a screen
//   `2:255`                             something typed, or a link shown as text
//   _To download:_                      a lead-in, only at the start of a step or a line
//   [Sign in](sign-in.md)               a link to another topic, by its file name
//   [Quran.com](https://quran.com)      a link to a web page
//   the ribbon button {ribbon}          a small picture of that button, after the words that name it

const ESCAPES: Record<string, string> = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' };

export const escapeHtml = (text: string) => text.replace(/[&<>"]/g, char => ESCAPES[char]!);

/** Puts values into a sentence such as "Results for “{q}”". */
export const fill = (text: string, values: Record<string, string | number>) => text.replace(/\{(\w+)\}/g, (_, key: string) => escapeHtml(String(values[key] ?? '')));

const LEAD_IN = /^_(.+?)_(?=\s|$)/;
/** Anything written as a link. The build refuses a target that is not a topic file or an https address. */
const LINK = /\[([^\]]+)\]\(([^)\s]*)\)/g;
const TOPIC_TARGET = /^([a-z0-9]+(?:-[a-z0-9]+)*)\.md$/;
/** A button picture, with the space before it. The build refuses a name that site.json does not list. */
const BUTTON = /(\s?)\{([a-z][a-z0-9-]*)\}/g;
/** The same in a sentence that is already HTML: the word before the picture, and any punctuation after it. */
const BUTTON_IN_HTML = /(?:([^\s<>]+) )?\{([a-z][a-z0-9-]*)\}([.,;:)]*)/g;

/** The topic a link target names, or undefined when the target is a web address. */
export const linkedTopic = (target: string) => TOPIC_TARGET.exec(target)?.[1];

export const isWebLink = (target: string) => /^https:\/\/\S+$/.test(target);

/** What a sentence needs to be drawn: the path the site is served under, and the file of each button picture. */
export interface Draw {
  /** Where this language's pages are, such as /help/ar/. Links to topics start here. */
  base: string;
  /** Where the files every language shares are, such as /help/. Pictures come from here. */
  root: string;
  buttons: Record<string, string>;
}

/**
 * A sentence as HTML. With `links` off, a link stays plain words, for a sentence that is drawn inside a link of
 * its own, such as a row in a list.
 */
export function inline(text: string, { base, root, buttons }: Draw, links = true): string {
  return escapeHtml(text)
    .replace(LEAD_IN, '<span class="leadin">$1</span>')
    .replace(LINK, (whole: string, words: string, target: string) => {
      if (!links) return words;
      const topic = linkedTopic(target);
      if (topic) return `<a class="ln" href="${base}${topic}">${words}</a>`;
      return isWebLink(target) ? `<a class="ln" href="${target}" rel="noopener">${words}</a>` : whole;
    })
    .replace(/\*\*(.+?)\*\*/g, '<b>$1</b>')
    .replace(/`(.+?)`/g, '<code>$1</code>')
    // Last, so the word before the picture is plain text by now. The picture and that word are kept on one line,
    // because a picture alone at the start of a line reads as part of the next words. It has no description:
    // the words already name the button.
    .replace(BUTTON_IN_HTML, (whole: string, word: string | undefined, name: string, after: string) => {
      if (!Object.hasOwn(buttons, name)) return whole;
      const picture = `<img class="bp" src="${root}img/${buttons[name]}" width="26" height="26" alt="">`;
      return word ? `<span class="nb">${word}&nbsp;${picture}${after}</span>` : `${picture}${after}`;
    });
}

/** The sentence without its marks, for search and for the page description. */
export function plain(text: string): string {
  return text.replace(LEAD_IN, '$1').replace(LINK, '$1').replace(BUTTON, '').replace(/\*\*(.+?)\*\*/g, '$1').replace(/`(.+?)`/g, '$1');
}

/** Every **label** in a sentence. */
export function labels(text: string): string[] {
  return [...text.matchAll(/\*\*(.+?)\*\*/g)].map(match => match[1]!);
}

/** The target of every link in a sentence. */
export function linkTargets(text: string): string[] {
  return [...text.matchAll(LINK)].map(match => match[2]!);
}

/** The name of every button picture in a sentence. */
export function buttonNames(text: string): string[] {
  return [...text.matchAll(BUTTON)].map(match => match[2]!);
}
