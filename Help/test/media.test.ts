import { describe, expect, test } from 'bun:test';
import { changedInPlace, inPlaceMessage } from '../src/media.ts';
import type { MediaManifest } from '../src/types.ts';

const file = (sha256: string) => ({ w: 720, h: 1565, bytes: 1000, sha256 });
const manifest: MediaManifest = { repo: 'owner/name', release: 'help-media-1', files: { 'sign-in-1.jpg': file('a'.repeat(64)), 'notes-1.jpg': file('b'.repeat(64)) } };

describe('bun run media add', () => {
  test('refuses a file that would change the contents of a name the media list already has', () => {
    const files = [
      { name: 'sign-in-1.jpg', sha256: 'c'.repeat(64) },
      { name: 'notes-1.jpg', sha256: 'b'.repeat(64) },
      { name: 'sign-in-1-v2.jpg', sha256: 'c'.repeat(64) },
    ];
    expect(changedInPlace(manifest, files)).toEqual(['sign-in-1.jpg']);
  });

  test('takes a new name, and the same file again', () => {
    expect(changedInPlace(manifest, [{ name: 'sign-in-1-v2.jpg', sha256: 'c'.repeat(64) }, { name: 'notes-1.jpg', sha256: 'b'.repeat(64) }])).toEqual([]);
  });

  test('says why, and what to do', () => {
    const message = inPlaceMessage(['sign-in-1.jpg']);
    expect(message).toContain('already in media.json with other contents: sign-in-1.jpg');
    expect(message).toContain('never changed in place, because browsers keep it for a year');
    expect(message).toContain('such as sign-in-1-v2.jpg');
    expect(message).toContain('take the old name out of media.json');
    expect(message).toEndWith('Nothing was added.');
  });
});
