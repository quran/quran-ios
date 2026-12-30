import { describe, expect, test } from 'bun:test';
import { HELP_DIR, loadContent, topicMedia, topicText } from '../src/content.ts';

// The tests describe the site at its own address, whatever address this machine or CI builds it for.
delete process.env.HELP_URL;

/** The name where no Latin letter or digit touches it: an underscore, as in a lead-in, is not part of a name. */
const whole = (latin: string) => new RegExp(`(?<![A-Za-z0-9])${latin}(?![A-Za-z0-9])`, 'i');

// The owner's rule for Arabic pages: Arabic letters only, product names too. content/ar/README.md has the table
// and the reasons. A name that is added there is added here.
const NAMES: [latin: RegExp, arabic: string][] = [
  [whole('iPhone'), 'آيفون'],
  [whole('iPad'), 'آيباد'],
  [whole('Quran\\.com'), 'موقع القرآن'],
  [whole('iCloud'), 'آي كلاود'],
  [whole('Wi-?Fi'), 'واي فاي'],
  [whole('App Store'), 'آب ستور'],
  [whole('Apple'), 'آبل'],
  [whole('Mac'), 'ماك'],
  [whole('Google Play'), 'جوجل بلاي'],
  [whole('Android'), 'أندرويد'],
  [whole('TestFlight'), 'تست فلايت'],
  [whole('Quran Foundation'), 'مؤسسة قرآن'],
];

/**
 * A sentence without the 4 places where a Latin name stays as it is:
 *
 * - `code`: an address, a file name, something the reader types.
 * - **a label**: the exact words on a button or a screen. `bun run labels` compares them with the app's Arabic
 *   strings, and some of those write "Quran.com" in Latin.
 * - «words quoted from a screen or a picture», which is how a picture's description names a label.
 * - the target of a link.
 */
const runningText = (text: string) =>
  text
    .replace(/`[^`]*`/g, ' ')
    .replace(/\*\*.+?\*\*/g, ' ')
    .replace(/«[^»]*»/g, ' ')
    .replace(/\]\([^)\s]*\)/g, ']');

/** What to write in place of each Latin name the sentence has in its running text. */
const latinNames = (text: string) => NAMES.flatMap(([latin, arabic]) => (latin.exec(runningText(text)) ?? []).map(found => `${found} is ${arabic}`));

/** Every string in a translation's site.json, with where it is. */
function strings(value: unknown, at: string): { at: string; text: string }[] {
  if (typeof value === 'string') return [{ at, text: value }];
  if (value && typeof value === 'object') return Object.entries(value).flatMap(([key, inner]) => strings(inner, `${at}.${key}`));
  return [];
}

describe('Arabic pages write product names in Arabic letters', () => {
  const arabic = loadContent(HELP_DIR, 'ar');

  test('in every topic: the title, the sentences, the captions and the picture descriptions', () => {
    const found: string[] = [];
    for (const topic of arabic.topics) {
      // `keywords` are not checked: people also type the Latin names into search.
      for (const text of [topic.title, ...topicText(topic), ...topicMedia(topic).map(item => item.alt)]) {
        for (const name of latinNames(text)) found.push(`ar/topics/${topic.id}.md: ${name}, in "${text}"`);
      }
    }
    expect(found).toEqual([]);
  });

  test("in the site's own words", () => {
    const found = strings(arabic.words, 'ar/site.json').flatMap(({ at, text }) => latinNames(text).map(name => `${at}: ${name}, in "${text}"`));
    expect(found).toEqual([]);
  });

  test('a Latin name in a sentence is found, with the Arabic for it', () => {
    expect(latinNames('أدِر iPhone أو iPad إلى الوضع الأفقي.')).toEqual(['iPhone is آيفون', 'iPad is آيباد']);
    expect(latinNames('تتزامن مع Quran.com ومع أجهزتك الأخرى.')).toEqual(['Quran.com is موقع القرآن']);
    expect(latinNames('_iCloud:_ فاستخدم wifi أو Wi-Fi.')).toEqual(['iCloud is آي كلاود', 'wifi is واي فاي']);
    expect(latinNames('يفتح الرابط App Store على Mac، و Google Play على Android.')).toEqual(['App Store is آب ستور', 'Mac is ماك', 'Google Play is جوجل بلاي', 'Android is أندرويد']);
    expect(latinNames('نسخة من TestFlight بحساب Apple من Quran Foundation.')).toEqual(['Apple is آبل', 'TestFlight is تست فلايت', 'Quran Foundation is مؤسسة قرآن']);
  });

  test('a label, words quoted from a screen, code and a link target keep their Latin letters', () => {
    expect(latinNames('اضغط على **أعد المحاولة** إذا ظهرت **لم يقبل Quran.com التغييرات**.')).toEqual([]);
    expect(latinNames('رسالة «تسجيل الخروج من Quran.com؟» وتحتها «إلغاء».')).toEqual([]);
    expect(latinNames('القائمة على موقع القرآن (`quran.com`).')).toEqual([]);
    expect(latinNames('من [موقع القرآن](https://quran.com) على آيفون.')).toEqual([]);
    // The words of a link are running text.
    expect(latinNames('من [Quran.com](https://quran.com).')).toEqual(['Quran.com is موقع القرآن']);
  });

  test('iOS and version numbers stay as the Arabic screens show them', () => {
    expect(latinNames('في iOS 18 وما قبله، وفي الإصدار 3.1.')).toEqual([]);
  });
});
