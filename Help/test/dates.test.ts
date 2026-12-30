import { describe, expect, test } from 'bun:test';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { build } from '../src/build.ts';
import { HELP_DIR, loadContent } from '../src/content.ts';
import { fileDates, parseLog, withDates } from '../src/dates.ts';
import { dayText, siteMap, topicPage } from '../src/render.ts';

// The tests describe the site at its own address, whatever address this machine or CI builds it for.
delete process.env.HELP_URL;

const content = loadContent();
const arabic = loadContent(HELP_DIR, 'ar');

// Every date here is written in the test. None comes from this repository's history or from today.
const FIRST = '2026-11-03T09:15:00+02:00';
const SECOND = '2026-12-01T22:40:00-08:00';
const THIRD = '2026-12-29T07:05:00+03:00';
const LAST = '2026-12-30T08:00:00+03:00';

describe('when a page last changed', () => {
  test('is the newest commit that touched its file', () => {
    const log = `@${THIRD}\n\ncontent/topics/sign-in.md\n@${SECOND}\n\ncontent/topics/sign-in.md\ncontent/ar/topics/sign-in.md\n@${FIRST}\n\ncontent/site.json\n`;
    expect([...parseLog(log)]).toEqual([
      ['content/topics/sign-in.md', THIRD],
      ['content/ar/topics/sign-in.md', SECOND],
      ['content/site.json', FIRST],
    ]);
    // The order git lists commits in is not relied on.
    expect(parseLog(`@${FIRST}\n\na.md\n@${THIRD}\n\na.md\n@${SECOND}\n\na.md\n`).get('a.md')).toBe(THIRD);
    expect(parseLog('').size).toBe(0);
  });

  describe('read from git', () => {
    /** Runs git in a folder, with nothing taken from this machine's own git settings. */
    const git = (dir: string, args: string[], date = FIRST) => {
      const env = { ...process.env, GIT_CONFIG_GLOBAL: '/dev/null', GIT_CONFIG_NOSYSTEM: '1', GIT_AUTHOR_NAME: 'A', GIT_AUTHOR_EMAIL: 'a@example.com', GIT_COMMITTER_NAME: 'A', GIT_COMMITTER_EMAIL: 'a@example.com', GIT_AUTHOR_DATE: date, GIT_COMMITTER_DATE: date };
      const done = spawnSync('git', ['-C', dir, ...args], { encoding: 'utf8', env });
      if (done.status !== 0) throw new Error(`git ${args.join(' ')}: ${done.stderr}`);
    };
    const write = (dir: string, path: string, text: string) => {
      mkdirSync(join(dir, path, '..'), { recursive: true });
      writeFileSync(join(dir, path), text);
    };
    /** A repository whose Help folder has 2 committed topics, one of them changed later, and 1 file never committed. */
    const repository = () => {
      const root = mkdtempSync(join(tmpdir(), 'help-dates-'));
      const repo = join(root, 'repo');
      mkdirSync(repo);
      git(repo, ['init', '-q', '-b', 'main']);
      write(repo, 'Help/content/topics/one.md', 'one\n');
      write(repo, 'Help/content/ar/topics/one.md', 'واحد\n');
      write(repo, 'Other/notes.md', 'notes\n');
      git(repo, ['add', '.']);
      git(repo, ['commit', '-q', '-m', 'first'], FIRST);
      write(repo, 'Help/content/topics/two.md', 'two\n');
      git(repo, ['add', '.']);
      git(repo, ['commit', '-q', '-m', 'second'], SECOND);
      write(repo, 'Help/content/topics/one.md', 'one, changed\n');
      git(repo, ['add', '.']);
      git(repo, ['commit', '-q', '-m', 'third'], THIRD);
      write(repo, 'Help/content/topics/new.md', 'not committed yet\n');
      return { root, repo };
    };

    test('each file has the date of its own last commit, and a file that was never committed has none', () => {
      const { root, repo } = repository();
      try {
        const dates = fileDates(join(repo, 'Help'));
        expect(Object.fromEntries(dates)).toEqual({
          'content/topics/one.md': THIRD,
          'content/ar/topics/one.md': FIRST,
          'content/topics/two.md': SECOND,
        });
      } finally {
        rmSync(root, { recursive: true, force: true });
      }
    });

    test('a shallow clone gives no dates, because its one commit seems to have written every file', () => {
      const { root, repo } = repository();
      try {
        git(root, ['clone', '-q', '--depth', '1', `file://${repo}`, 'shallow']);
        expect(fileDates(join(root, 'shallow/Help')).size).toBe(0);
        // A clone with the whole history and no file contents, which is what CI makes, has them all.
        // The old contents of a changed file and of a renamed one are then not in the clone. git would have to
        // fetch them to look for renames, and here it may not: the dates must come from file names alone.
        write(repo, 'Help/content/topics/three.md', `${'a line of a topic\n'.repeat(20)}`);
        git(repo, ['add', '.']);
        git(repo, ['commit', '-q', '-m', 'fourth'], THIRD);
        git(repo, ['mv', 'Help/content/topics/three.md', 'Help/content/topics/four.md']);
        write(repo, 'Help/content/topics/four.md', `${'a line of a topic\n'.repeat(20)}one more line\n`);
        git(repo, ['add', '.']);
        git(repo, ['commit', '-q', '-m', 'fifth'], LAST);
        git(repo, ['config', 'uploadpack.allowFilter', 'true']);
        git(root, ['clone', '-q', '--filter=blob:none', `file://${repo}`, 'blobless']);
        // The clone can no longer reach where it came from, and is told not to fetch. If git needed a file's
        // contents the command would fail, and there would be no dates.
        rmSync(repo, { recursive: true, force: true });
        process.env.GIT_NO_LAZY_FETCH = '1';
        try {
          const dates = fileDates(join(root, 'blobless/Help'));
          expect(dates.get('content/topics/one.md')).toBe(THIRD);
          expect(dates.get('content/topics/four.md')).toBe(LAST);
          // Every path git ever saw is there, also one that was renamed away. No page asks for that one.
          expect([...dates.keys()].sort()).toEqual(['content/ar/topics/one.md', 'content/topics/four.md', 'content/topics/new.md', 'content/topics/one.md', 'content/topics/three.md', 'content/topics/two.md']);
        } finally {
          delete process.env.GIT_NO_LAZY_FETCH;
        }
      } finally {
        rmSync(root, { recursive: true, force: true });
      }
    });

    test('a folder that is not in a git repository gives no dates', () => {
      const dir = mkdtempSync(join(tmpdir(), 'help-dates-'));
      try {
        write(dir, 'content/topics/one.md', 'one\n');
        expect(fileDates(dir).size).toBe(0);
      } finally {
        rmSync(dir, { recursive: true, force: true });
      }
    });
  });

  test('each language has the dates of its own files, and the home page the newest of them', () => {
    const dates = new Map([
      ['content/topics/sign-in.md', SECOND],
      ['content/topics/sign-out.md', FIRST],
      ['content/ar/topics/sign-in.md', THIRD],
      ['content/ar/site.json', FIRST],
    ]);
    const english = withDates(content, dates).updated!;
    expect(english.get('sign-in')).toBe(SECOND);
    expect(english.get('sign-out')).toBe(FIRST);
    expect(english.has('notes')).toBe(false);
    expect(english.get('')).toBe(SECOND);
    const translated = withDates(arabic, dates).updated!;
    expect(translated.get('sign-in')).toBe(THIRD);
    expect(translated.has('sign-out')).toBe(false);
    expect(translated.get('')).toBe(THIRD);
    expect(withDates(content, new Map()).updated!.size).toBe(0);
  });
});

describe('the date on a page', () => {
  test('is the day the change was made, in the page\'s language and digits', () => {
    expect(dayText(content.lang, THIRD)).toBe('29 December 2026');
    expect(dayText(arabic.lang, THIRD)).toBe('٢٩ ديسمبر ٢٠٢٦');
    // 22:40 in California is already the next day in most of the world. The page keeps the day of the change.
    expect(dayText(content.lang, SECOND)).toBe('1 December 2026');
    expect(dayText(arabic.lang, FIRST)).toBe('٣ نوفمبر ٢٠٢٦');
  });

  test('is one quiet line at the end of the topic', () => {
    const dated = { content: { ...content, updated: new Map([['sign-in', THIRD]]) }, base: '/help/' };
    const html = topicPage(dated, content.byId.get('sign-in')!);
    expect(html).toContain('<p class="updated">Updated <time datetime="2026-12-29">29 December 2026</time></p>');
    expect(html.indexOf('class="updated"')).toBeGreaterThan(html.indexOf('class="know"'));
    expect(html.indexOf('class="updated"')).toBeLessThan(html.indexOf('class="rel"'));
    const translated = { content: { ...arabic, updated: new Map([['sign-in', THIRD]]) }, base: '/help/ar/', root: '/help/' };
    expect(topicPage(translated, arabic.byId.get('sign-in')!)).toContain('<p class="updated">آخر تحديث: <time datetime="2026-12-29">٢٩ ديسمبر ٢٠٢٦</time></p>');
  });

  test('is left out where git has no history for the topic', () => {
    const other = { content: { ...content, updated: new Map([['sign-out', THIRD]]) }, base: '/help/' };
    expect(topicPage(other, content.byId.get('sign-in')!)).not.toContain('class="updated"');
    expect(topicPage({ content, base: '/help/' }, content.byId.get('sign-in')!)).not.toContain('class="updated"');
  });
});

describe('the sitemap', () => {
  const topics = [content.byId.get('sign-in')!, content.byId.get('sign-out')!];

  test('says when a page last changed, and says nothing for a page without a date', () => {
    const map = siteMap([{ ...content, topics, updated: new Map([['', SECOND], ['sign-in', THIRD]]) }]);
    expect(map).toContain(`<url><loc>${content.url}</loc><lastmod>${SECOND}</lastmod></url>`);
    expect(map).toContain(`<url><loc>${content.url}sign-in</loc><lastmod>${THIRD}</lastmod></url>`);
    expect(map).toContain(`<url><loc>${content.url}sign-out</loc></url>`);
  });

  test('has no dates at all without history', () => {
    expect(siteMap([{ ...content, topics }])).not.toContain('lastmod');
  });
});

describe('a build', () => {
  const built = async (dates: Map<string, string>, read: (out: string) => void) => {
    const out = mkdtempSync(join(tmpdir(), 'help-build-'));
    const log = console.log;
    console.log = () => {};
    try {
      await build(out, undefined, true, dates);
      read(out);
    } finally {
      console.log = log;
      rmSync(out, { recursive: true, force: true });
    }
  };

  test('without history still builds, with no date on a page and none in the sitemap', async () => {
    await built(new Map(), out => {
      expect(readFileSync(join(out, 'help/sign-in.html'), 'utf8')).not.toContain('class="updated"');
      const map = readFileSync(join(out, 'help/sitemap.xml'), 'utf8');
      expect(map).toContain(`<loc>${content.url}sign-in</loc>`);
      expect(map).not.toContain('lastmod');
    });
  });

  test('puts each language\'s own date on its page and in the sitemap', async () => {
    const dates = new Map([
      ['content/topics/sign-in.md', FIRST],
      ['content/ar/topics/sign-in.md', THIRD],
    ]);
    await built(dates, out => {
      expect(readFileSync(join(out, 'help/sign-in.html'), 'utf8')).toContain('<time datetime="2026-11-03">3 November 2026</time>');
      expect(readFileSync(join(out, 'help/ar/sign-in.html'), 'utf8')).toContain('<time datetime="2026-12-29">٢٩ ديسمبر ٢٠٢٦</time>');
      expect(readFileSync(join(out, 'help/sign-out.html'), 'utf8')).not.toContain('class="updated"');
      const map = readFileSync(join(out, 'help/sitemap.xml'), 'utf8');
      expect(map).toContain(`<url><loc>${content.url}sign-in</loc><lastmod>${FIRST}</lastmod></url>`);
      expect(map).toContain(`<url><loc>${content.url}ar/sign-in</loc><lastmod>${THIRD}</lastmod></url>`);
      expect(map).toContain(`<url><loc>${content.url}sign-out</loc></url>`);
    });
  });
});
