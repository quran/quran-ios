import { describe, expect, test } from 'bun:test';
import { formatTopic, parseTopic } from '../src/topic.ts';
import type { Block, Note, Step, Topic } from '../src/types.ts';

const SOURCE = `---
title: Repeat an ayah
type: how
tags: audio, memorization
keywords: loop, hifz
related: audio-options
---

Tap and hold an ayah, then tap **Repeat**.

_The quick way:_ tap and hold an ayah.

![The ayah menu.](menu.jpg)
![A clip of the loop.](loop.mp4 "The ayah plays again.")

| Setting | Meaning |
| --- | --- |
| **Loop** | Plays until you stop. |

For a set number of repeats, follow these steps.

1. Tap the audio options button.
   ![The audio bar.](bar.jpg)
   ![The options.](options.jpg "Audio Options")
2. Set **Repeat Count**.

## Good to know

- The counts stay for the next time.
- _To stop:_ set both counts to **1×**.
  ![The wheel at 1×.](wheel.jpg)
  ![The second wheel.](wheel-2.jpg "Both wheels")
`;

const WITH_WARNINGS = `---
title: Delete a collection
type: how
tags: collections
---

Tap and hold the collection, then tap **Delete**.

1. Tap and hold the collection.

> [!WARNING]
> An empty collection is deleted immediately.
> The app does not ask first.

## Good to know

- **Favorites** cannot be deleted.

> [!WARNING]
> Removing an ayah cannot be undone.

- Each collection needs its own name.
`;

describe('a warning', () => {
  const topic = parseTopic('delete', WITH_WARNINGS);

  test('is a block of its own, with its lines joined', () => {
    expect(topic.blocks).toEqual([
      { kind: 'steps', numbered: true, items: [{ text: 'Tap and hold the collection.', media: [] }] },
      { kind: 'warning', text: 'An empty collection is deleted immediately. The app does not ask first.' },
    ]);
  });

  test('sits among the notes under Good to know, in the order written', () => {
    expect(topic.know).toEqual([
      { text: '**Favorites** cannot be deleted.', media: [] },
      { text: 'Removing an ayah cannot be undone.', media: [], warning: true },
      { text: 'Each collection needs its own name.', media: [] },
    ]);
  });

  test('is written back in the form GitHub draws as a warning', () => {
    const written = formatTopic(topic);
    expect(written).toContain('\n> [!WARNING]\n> An empty collection is deleted immediately. The app does not ask first.\n');
    expect(parseTopic('delete', written)).toEqual(topic);
  });

  test('is written under Good to know with an empty line before and after it', () => {
    expect(formatTopic(topic)).toEndWith('## Good to know\n\n- **Favorites** cannot be deleted.\n\n> [!WARNING]\n> Removing an ayah cannot be undone.\n\n- Each collection needs its own name.\n');
  });

  const read = (body: string) => parseTopic('bad', `---\ntitle: T\ntype: how\ntags: a\n---\n\nAnswer.\n\n${body}`);
  const STEP: Block = { kind: 'steps', numbered: true, items: [{ text: 'Step.', media: [] }] };

  test('follows a list with or without an empty line', () => {
    const expected: Block[] = [STEP, { kind: 'warning', text: 'Text.' }];
    expect(read('1. Step.\n> [!WARNING]\n> Text.\n').blocks).toEqual(expected);
    expect(read('1. Step.\n\n> [!WARNING]\n> Text.\n').blocks).toEqual(expected);
  });

  test('is read without a space after ">", and as the last line of a file', () => {
    expect(read('> [!WARNING]\n>Text.').blocks).toEqual([{ kind: 'warning', text: 'Text.' }]);
  });

  test('2 warnings that follow each other stay 2 warnings', () => {
    const expected: Block[] = [
      { kind: 'warning', text: 'One.' },
      { kind: 'warning', text: 'Two.' },
    ];
    expect(read('> [!WARNING]\n> One.\n> [!WARNING]\n> Two.\n').blocks).toEqual(expected);
    expect(read('> [!WARNING]\n> One.\n\n> [!WARNING]\n> Two.\n').blocks).toEqual(expected);
  });

  test('can be the first or the last line under Good to know', () => {
    const know = read('## Good to know\n\n> [!WARNING]\n> First.\n\n- A note.\n\n> [!WARNING]\n> Last.\n').know;
    expect(know.map(note => [note.text, !!note.warning])).toEqual([
      ['First.', true],
      ['A note.', false],
      ['Last.', true],
    ]);
  });

  test('is read the same from a file with Windows line endings', () => {
    expect(parseTopic('delete', WITH_WARNINGS.replace(/\n/g, '\r\n'))).toEqual(topic);
  });

  const wrong = (body: string) => () => read(body);
  test('a quote that is not a warning is refused', () => expect(wrong('> Some quote.\n')).toThrow('bad.md:9'));
  test('a warning with no text is refused', () => expect(wrong('> [!WARNING]\n')).toThrow('needs its text'));
  test('a warning with its text after an empty line is refused', () => expect(wrong('> [!WARNING]\n\n> Text.\n')).toThrow('bad.md:9: A warning needs its text'));
  test('a warning indented under a step is refused', () => expect(wrong('1. Step.\n   > [!WARNING]\n   > Text.\n')).toThrow('bad.md:10: A warning is not part of a step'));
  test('a warning between a step and its picture is refused', () => expect(wrong('1. Step.\n> [!WARNING]\n> Text.\n   ![A.](a.jpg)\n')).toThrow('bad.md:12: A line that starts with spaces'));
  test('a warning before the answer is refused', () => expect(() => parseTopic('bad', '---\ntitle: T\ntype: how\ntags: a\n---\n\n> [!WARNING]\n> Text.\n\nAnswer.\n')).toThrow('starts with the answer'));
});

describe('a topic that is written and read back', () => {
  const step: Step = { text: 'Tap **Delete**.', media: [{ file: 'a.jpg', alt: 'A.' }] };
  const samples: Block[] = [
    { kind: 'text', text: 'A paragraph.' },
    { kind: 'media', items: [{ file: 'a.jpg', alt: 'A.', caption: 'One.' }, { file: 'b.jpg', alt: 'B.' }] },
    { kind: 'table', head: ['A', 'B'], rows: [['1', '2']] },
    { kind: 'steps', numbered: true, items: [step, { text: 'Done.', media: [] }] },
    { kind: 'steps', numbered: false, items: [step] },
    { kind: 'warning', text: 'This cannot be undone.' },
  ];
  const topic = (blocks: Block[], know: Note[]): Topic => ({ id: 't', title: 'T', type: 'how', tags: ['a'], keywords: [], related: [], needs: [], draft: false, answer: 'Answer.', blocks, know });
  const readBack = (written: Topic) => parseTopic('t', formatTopic(written));

  test('keeps any 2 blocks apart and in order', () => {
    for (const first of samples) {
      for (const second of samples) {
        // 2 lists of the same kind that follow each other are 1 list.
        if (first.kind === 'steps' && second.kind === 'steps' && first.numbered === second.numbered) continue;
        const written = topic([first, second], [step]);
        expect(readBack(written)).toEqual(written);
      }
    }
  });

  test('keeps notes and warnings under Good to know in order', () => {
    const lines: Note[] = [step, { text: 'A note.', media: [] }, { text: 'This cannot be undone.', media: [], warning: true }];
    for (const first of lines) {
      for (const second of lines) {
        for (const third of lines) {
          const written = topic([], [first, second, third]);
          expect(readBack(written)).toEqual(written);
        }
      }
    }
  });
});

describe('a topic file', () => {
  const topic = parseTopic('repeat', SOURCE);

  test('reads the header', () => {
    expect(topic).toMatchObject({ id: 'repeat', title: 'Repeat an ayah', type: 'how', tags: ['audio', 'memorization'], keywords: ['loop', 'hifz'], related: ['audio-options'], draft: false });
  });

  test('takes the first paragraph as the answer', () => {
    expect(topic.answer).toBe('Tap and hold an ayah, then tap **Repeat**.');
  });

  test('keeps the blocks in the order they are written', () => {
    expect(topic.blocks.map(block => block.kind)).toEqual(['text', 'media', 'table', 'text', 'steps']);
  });

  test('reads pictures, with captions and side by side', () => {
    expect(topic.blocks[1]).toEqual({
      kind: 'media',
      items: [
        { file: 'menu.jpg', alt: 'The ayah menu.' },
        { file: 'loop.mp4', alt: 'A clip of the loop.', caption: 'The ayah plays again.' },
      ],
    });
  });

  test('reads a table', () => {
    expect(topic.blocks[2]).toEqual({ kind: 'table', head: ['Setting', 'Meaning'], rows: [['**Loop**', 'Plays until you stop.']] });
  });

  test('puts pictures under the step they are indented under', () => {
    const steps = topic.blocks[4];
    expect(steps).toMatchObject({ kind: 'steps', numbered: true });
    if (steps?.kind !== 'steps') throw new Error('not steps');
    expect(steps.items.map(step => step.media.length)).toEqual([2, 0]);
    expect(steps.items[0]!.media[1]).toEqual({ file: 'options.jpg', alt: 'The options.', caption: 'Audio Options' });
  });

  test('reads Good to know', () => {
    expect(topic.know.map(note => note.text)).toEqual(['The counts stay for the next time.', '_To stop:_ set both counts to **1×**.']);
  });

  test('puts pictures under the note they are indented under', () => {
    expect(topic.know.map(note => note.media.length)).toEqual([0, 2]);
    expect(topic.know[1]!.media[1]).toEqual({ file: 'wheel-2.jpg', alt: 'The second wheel.', caption: 'Both wheels' });
  });

  test('writes back the same text', () => {
    expect(formatTopic(topic)).toBe(SOURCE);
  });

  test('reads a bulleted list as alternatives, not numbered steps', () => {
    const ways = parseTopic('ways', '---\ntitle: T\ntype: explain\ntags: audio\n---\n\nAnswer.\n\n- One way.\n- Another way.\n');
    expect(ways.blocks[0]).toMatchObject({ kind: 'steps', numbered: false });
  });
});

describe('a topic file that is wrong says where', () => {
  const wrong = (body: string) => () => parseTopic('bad', body);

  test('no header', () => expect(wrong('Answer.\n')).toThrow('bad.md:1'));
  test('unknown header key', () => expect(wrong('---\ntitle: T\ntype: how\ntags: a\nauthor: me\n---\n\nAnswer.\n')).toThrow('bad.md:5: Unknown header line'));
  test('unknown type', () => expect(wrong('---\ntitle: T\ntype: guide\ntags: a\n---\n\nAnswer.\n')).toThrow('needs a type'));
  test('no answer paragraph', () => expect(wrong('---\ntitle: T\ntype: how\ntags: a\n---\n\n1. Step.\n')).toThrow('starts with the answer'));
  test('another heading', () => expect(wrong('---\ntitle: T\ntype: how\ntags: a\n---\n\nAnswer.\n\n## Notes\n')).toThrow('bad.md:9: The only heading'));
  test('a picture line that is malformed', () => expect(wrong('---\ntitle: T\ntype: how\ntags: a\n---\n\nAnswer.\n\n![no file]\n')).toThrow('bad.md:9: A picture line'));
  test('a table with uneven rows', () => expect(wrong('---\ntitle: T\ntype: how\ntags: a\n---\n\nAnswer.\n\n| a | b |\n| --- | --- |\n| 1 |\n')).toThrow('same number of cells'));
  test('an indented line with no step or note above it', () => expect(wrong('---\ntitle: T\ntype: how\ntags: a\n---\n\nAnswer.\n\nText.\n\n   ![A.](a.jpg)\n')).toThrow('bad.md:11: A line that starts with spaces'));
});

describe('what a topic adds beyond its text', () => {
  const head = '---\ntitle: T\ntype: how\ntags: a\nrelated: b\nneeds: internet, account\nmap: page\n---\n\nAnswer.\n';

  test('the header names what the topic needs and the map it draws, and writes them back in place', () => {
    const topic = parseTopic('t', head);
    expect(topic.needs).toEqual(['internet', 'account']);
    expect(topic.map).toBe('page');
    expect(formatTopic(topic)).toBe(head);
    expect(parseTopic('t', '---\ntitle: T\ntype: how\ntags: a\n---\n\nAnswer.\n')).toMatchObject({ needs: [] });
  });

  test('a picture line can name the end of the screenshot to show', () => {
    const source = `${head}\n![The top bar.](a.jpg#top)\n![A message.](b.jpg#bottom "The message.")\n![All of it.](c.jpg)\n`;
    const topic = parseTopic('t', source);
    expect(topic.blocks[0]).toEqual({
      kind: 'media',
      items: [
        { file: 'a.jpg', alt: 'The top bar.', focus: 'top' },
        { file: 'b.jpg', alt: 'A message.', caption: 'The message.', focus: 'bottom' },
        { file: 'c.jpg', alt: 'All of it.' },
      ],
    });
    expect(formatTopic(topic)).toBe(source);
  });

  test('any other word after "#" is refused', () => {
    expect(() => parseTopic('bad', `${head}\n![A.](a.jpg#middle)\n`)).toThrow('bad.md:12: After "#" a picture line takes top or bottom');
    expect(() => parseTopic('bad', `${head}\n![A.](a.jpg#top#bottom)\n`)).toThrow('After "#"');
  });
});
