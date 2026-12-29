import { describe, expect, test } from 'bun:test';
import { HELP_DIR, loadContent } from '../src/content.ts';
import { searchData } from '../src/render.ts';
import { buildIndex, lettersApart, search, tokens } from '../src/search.ts';
import arabicQuestions from './questions.ar.json';
import questions from './questions.json';

// The tests describe the site at its own address, whatever address this machine or CI builds it for.
delete process.env.HELP_URL;

// Real questions from Contact Us messages, with the topic each should find. `n` is how often it is asked.
// A question with `src` came from a reviewer and must be the first result; the others must be in the first 3.
interface Question {
  q: string;
  n: number;
  want: string[];
  src?: string;
}

const data = searchData({ content: loadContent(), base: '/help/' });
const index = buildIndex(data.docs, data.tags);

test('every question finds its topic', () => {
  const misses: string[] = [];
  for (const question of questions as Question[]) {
    const top = search(index, question.q).slice(0, question.src ? 1 : 3).map(doc => doc.id);
    if (!top.some(id => question.want.includes(id))) misses.push(`${question.q} → ${top.join(', ') || 'nothing'} (want ${question.want.join(' or ')})`);
  }
  expect(misses).toEqual([]);
});

test('every question names topics that exist', () => {
  const ids = new Set(data.docs.map(doc => doc.id));
  for (const question of questions as Question[]) for (const id of question.want) expect(ids.has(id)).toBe(true);
});

test('small words are ignored and plurals match', () => {
  expect(tokens('How do I make the bookmarks bigger?')).toEqual(['bookmark', 'bigger']);
  expect(search(index, 'the of and')).toEqual([]);
});

test('small words around a keyword do not hide it', () => {
  const first = (query: string) => search(index, query)[0]?.id;
  expect(first('bookmark page')).toBe('reading-bookmark');
  expect(first('how to bookmark a page')).toBe('reading-bookmark');
  expect(first('how do i bookmark the page')).toBe('reading-bookmark');
});

describe('a misspelled word', () => {
  const first = (query: string) => search(index, query)[0]?.id;

  test('finds the topic of the word it was meant to be', () => {
    const typos: [string, string][] = [
      ['bokmark', 'bookmark'],
      ['highlite', 'highlight'],
      ['translaton', 'translation'],
      ['tefsir', 'tafsir'],
      ['recitor', 'reciter'],
      ['syncng', 'syncing'],
      ['repeet ayah', 'repeat ayah'],
      ['downlod audio', 'download audio'],
    ];
    for (const [typed, meant] of typos) expect(`${typed} → ${first(typed)}`).toBe(`${typed} → ${first(meant)}`);
    expect(first('bookmarks dissapeared')).toBe('bookmarks-in-3-1');
  });

  test('is forgiven while the reader is still typing it', () => {
    expect(lettersApart('bokm', 'bookmark')).toBe(1);
    expect(first('bokm')).toBe(first('bookmark'));
  });

  test('is not guessed when nothing is close, or when the word is short', () => {
    for (const query of ['widget', 'carplay', 'sajdah', 'xyz', 'qzx']) expect(search(index, query)).toEqual([]);
  });

  test('counts letters that are wrong, missing, extra or swapped', () => {
    expect(lettersApart('reciter', 'reciter')).toBe(0);
    expect(lettersApart('recitor', 'reciter')).toBe(1);
    expect(lettersApart('recter', 'reciter')).toBe(1);
    expect(lettersApart('reciiter', 'reciter')).toBe(1);
    expect(lettersApart('reicter', 'reciter')).toBe(1);
    expect(lettersApart('widget', 'reciter')).toBeGreaterThan(2);
  });
});

test('other forms of a verb find the same topic, and the exact form comes first', () => {
  const first = (query: string) => search(index, query)[0]?.id;
  expect(first('the app crashes')).toBe('app-crashes');
  expect(first('stopped syncing')).toBe('not-syncing');
  expect(first('signin')).toBe('sign-in');
  // "grayed" is a keyword of one topic; "gray" is a theme in another.
  expect(first('grayed')).toBe('missing-option');
});

test('Arabic is read with one spelling per letter, without its marks, article and small words', () => {
  expect(tokens('كيف أضيف علامة مرجعية؟')).toEqual(['اضيف', 'علامه', 'مرجعيه']);
  expect(tokens('تكبير الخطّ في الترجمة')).toEqual(['تكبير', 'خط', 'ترجمه']);
  expect(tokens('للقارئ والتلاوة')).toEqual(['قاري', 'تلاوه']);
  expect(tokens('الصفحة ٤٢')).toEqual(['صفحه', '42']);
  expect(tokens('إلى أين')).toEqual([]);
});

test('every Arabic question finds its topic among the first 3 Arabic results', () => {
  const arabic = searchData({ content: loadContent(HELP_DIR, 'ar'), base: '/help/ar/', root: '/help/' });
  const arabicIndex = buildIndex(arabic.docs, arabic.tags);
  const misses: string[] = [];
  for (const question of arabicQuestions as Question[]) {
    const top = search(arabicIndex, question.q).slice(0, 3).map(doc => doc.id);
    if (!top.some(id => question.want.includes(id))) misses.push(`${question.q} → ${top.join(', ') || 'nothing'} (want ${question.want.join(' or ')})`);
  }
  expect(misses).toEqual([]);
});
