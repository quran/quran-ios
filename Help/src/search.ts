// Search for the help center. Ranks topics by how many of the reader's words they contain, with words in the
// title and the keywords counting most. The build writes the documents; the browser and the tests search them.

export interface SearchDoc {
  id: string;
  title: string;
  /** The answer as HTML, for showing a result. */
  answerHtml: string;
  answer: string;
  tags: string[];
  keywords: string[];
  /** The rest of the topic's words. */
  body: string;
}

interface Entry {
  doc: SearchDoc;
  title: string;
  exact: Set<string>;
  keys: string;
  answer: string;
  body: string;
}

export interface SearchIndex {
  entries: Entry[];
  /** The words of every title, keyword and answer, to find the word a misspelled one was meant to be. */
  words: string[];
}

/** Arabic letters that are written in more than one way become one, and the marks over and under letters go. */
const arabic = (text: string) =>
  text
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/[٠-٩]/g, digit => String(digit.charCodeAt(0) - 0x0660));

/** "الترجمة", "والترجمة" and "للترجمة" are the word "ترجمة". A word keeps at least 2 letters. */
const bare = (word: string) => word.replace(/^(?:وال|بال|فال|كال|لل|ال)(?=.{2})/, '');

const norm = (text: string) =>
  arabic(text.toLowerCase())
    .replace(/[’']/g, '')
    .replace(/[^\p{L}\p{N}:×]+/gu, ' ')
    .trim()
    .split(' ')
    .map(bare)
    .join(' ');

const STOP = new Set(
  norm(
    'a an the i my me we you your it its is are was be do does did can could how to in on of at for from with and or not no this that there here what where why when which app quran please want need get have has make use ' +
      'في من على إلى عن مع هل ما ماذا كيف أين لماذا متى هذا هذه ذلك التي الذي أن أو لا لم لن قد كل أي أنا أنت هو هي نحن تطبيق القرآن برنامج أريد ممكن لو سمحت',
  ).split(' '),
);

/** Cuts a plural's ending: "bookmarks" is "bookmark", "crashes" is "crash", "copies" is "copy". */
function stem(word: string): string {
  if (word.length > 4 && word.endsWith('ies')) return word.slice(0, -3) + 'y';
  if (word.length > 4 && /(sh|ch|x|ss|z)es$/.test(word)) return word.slice(0, -2);
  if (word.length > 3 && word.endsWith('s') && !word.endsWith('ss')) return word.slice(0, -1);
  return word;
}

/** "stopp" is "stop". A start shorter than 3 letters says too little, so "add" stays. */
const single = (word: string) => (word.length > 3 && word.at(-1) === word.at(-2) && !'lsfz'.includes(word.at(-1)!) ? word.slice(0, -1) : word);

/**
 * The start that the other forms of a verb share: "syncing" is "sync", "deleted" is "delet", "stopped" is "stop".
 * A topic that has only this start counts for half, so "grayed" still finds "grayed out" before "gray".
 */
function root(word: string): string {
  if (word.length > 5 && word.endsWith('ing')) return single(word.slice(0, -3));
  if (word.length > 4 && word.endsWith('ed') && !word.endsWith('eed')) return single(word.slice(0, -2));
  return word;
}

export const tokens = (query: string) =>
  norm(query)
    .split(' ')
    // A single letter says nothing, and would match every topic. A single digit can be a surah or a page.
    .filter(word => word && !STOP.has(word) && (word.length > 1 || /\d/.test(word)))
    .map(stem);

export function buildIndex(docs: SearchDoc[], tagTitles: Record<string, string>): SearchIndex {
  const pad = (text: string) => ` ${norm(text)} `;
  const entries = docs.map(doc => ({
    doc,
    title: pad(doc.title),
    exact: new Set(doc.keywords.map(keyword => tokens(keyword).join(' '))),
    keys: pad([...doc.keywords, ...doc.tags.map(tag => tagTitles[tag] ?? '')].join(' ')),
    answer: pad(doc.answer),
    body: pad(doc.body),
  }));
  const words = new Set<string>();
  for (const entry of entries) for (const word of `${entry.title}${entry.keys}${entry.answer}`.split(' ')) if (word.length >= MIN_TYPO) words.add(word);
  return { entries, words: [...words] };
}

/** A misspelled word has to be this long before search guesses what it was meant to be. */
const MIN_TYPO = 4;

/**
 * How many letters are wrong, missing, extra or swapped between `word` and the start of `other`.
 * The start, because a reader may still be typing: "bokm" is 1 letter away from the start of "bookmark".
 */
export function lettersApart(word: string, other: string): number {
  let before: number[] = [];
  let row = Array.from({ length: other.length + 1 }, (_, j) => j);
  for (let i = 1; i <= word.length; i++) {
    const next = [i];
    for (let j = 1; j <= other.length; j++) {
      const same = word[i - 1] === other[j - 1];
      let steps = Math.min(row[j]! + 1, next[j - 1]! + 1, row[j - 1]! + (same ? 0 : 1));
      if (i > 1 && j > 1 && word[i - 1] === other[j - 2] && word[i - 2] === other[j - 1]) steps = Math.min(steps, before[j - 2]! + 1);
      next.push(steps);
    }
    before = row;
    row = next;
  }
  return Math.min(...row);
}

/**
 * The words a misspelled word was most likely meant to be: the known words that start with the same letter and
 * are closest to it, within 1 letter, or 2 for a word of 8 letters or more. Empty when nothing is close.
 */
function meant(index: SearchIndex, word: string): string[] {
  if (word.length < MIN_TYPO) return [];
  let best = word.length >= 8 ? 2 : 1;
  let found: string[] = [];
  for (const other of index.words) {
    if (other[0] !== word[0]) continue;
    const apart = lettersApart(word, other);
    if (apart < best) found = [];
    if (apart <= best) {
      best = apart;
      found.push(other);
    }
  }
  return found;
}

export function search(index: SearchIndex, query: string): SearchDoc[] {
  const typed = tokens(query);
  if (!typed.length) return [];
  const phrase = ` ${norm(query)} `;
  const inAnyTopic = (word: string) => index.entries.some(entry => `${entry.title}${entry.keys}${entry.answer}${entry.body}`.includes(' ' + word));
  // Each typed word stands for itself and, at half worth, for the start its other forms share. A word that no
  // topic has may be misspelled: it then stands for the known words closest to it.
  const choices = typed.map(word => {
    const forms = [{ word, worth: 1 }];
    if (root(word) !== word) forms.push({ word: root(word), worth: 0.5 });
    if (forms.some(form => inAnyTopic(form.word))) return forms;
    const close = meant(index, word);
    return close.length ? [...new Set(close.map(stem))].map(other => ({ word: other, worth: 1 })) : forms;
  });
  const words = choices.map(choice => choice[0]!.word);
  const hits: { doc: SearchDoc; matched: number; score: number }[] = [];
  for (const entry of index.entries) {
    let matched = 0;
    let score = 0;
    for (const choice of choices) {
      let points = 0;
      for (const { word, worth } of choice) {
        const start = ' ' + word;
        let found = 0;
        if (entry.title.includes(start)) found += 6;
        if (entry.keys.includes(start)) found += 4;
        if (entry.answer.includes(start)) found += 3;
        if (entry.body.includes(start)) found += 1;
        points = Math.max(points, found * worth);
      }
      if (points) {
        matched++;
        score += points;
      }
    }
    // A whole keyword, whatever small words the reader put around it: "how to bookmark a page" is "bookmark page".
    if (entry.exact.has(words.join(' '))) score += 14;
    else if (words.length > 1 && entry.keys.includes(phrase)) score += 10;
    if (words.length > 1 && entry.title.includes(phrase)) score += 8;
    if (entry.title.startsWith(' ' + words[0])) score += 3;
    if (matched) hits.push({ doc: entry.doc, matched, score });
  }
  // A topic needs at least half of the words, unless no topic has that many.
  const need = Math.max(1, Math.ceil(words.length / 2));
  const good = hits.filter(hit => hit.matched >= need);
  return (good.length ? good : hits).sort((a, b) => b.matched - a.matched || b.score - a.score).map(hit => hit.doc);
}
