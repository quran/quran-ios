# Arabic topics

This folder is the Arabic version of the help center. `site.json` has the site's own words, `topics/` has one file per English topic with the same file name, and `labels-other.txt` lists bold labels that are on a screen but not in the app's Arabic strings.

A translated topic keeps everything but the words. The build fails when it does not.

## What to translate, and what to leave

| Translate | Leave exactly as in English |
| --- | --- |
| `title`, `keywords` | `type`, `tags`, `related`, `needs`, `map`, `draft` |
| the answer, steps, notes, warnings, table cells | file names of pictures, with `#top` or `#bottom` |
| the description in `![…]` and the caption in `"…"` | link targets: `(sign-in.md)`, `(https://…)` |
| the words of a link: `[…]` | button pictures: `{ribbon}`, `{cloud}` |
| the heading, which is `## معلومات مفيدة` | `> [!WARNING]`, and the order and number of blocks, steps and notes |

A lead-in keeps its marks: `_للتنزيل:_`.

## Bold labels are the app's own Arabic words

Bold means the exact words on the screen. Do not translate a label yourself. Ask for the app's words:

```sh
bun run labels -- --terms ar sign-in     # each bold label of the English topic, with the app's Arabic for it
bun run translation ar sign-in           # is the topic well formed, and does it still match English?
bun run labels                           # are all bold labels in the app's Arabic strings?
```

When the list gives 2 Arabic values for a label, look at the keys in `Core/Localization/Sources/Resources/ar.lproj/Localizable.strings` and take the one for that screen. A label marked "not an app string" is in `labels-other.txt`, or belongs to the Contact Us form, which is in English and stays in English.

The Arabic app does not always say what the English app says in the same place. In the ayah menu English has **Translation** and Arabic has **التفسير**. Follow the Arabic screen.

## Words to use

One word per thing, in every topic. When a word is not here, look for how another topic says it before you choose one.

| English | Arabic |
| --- | --- |
| reading bookmark | علامة موضع القراءة |
| a bookmark, bookmarks (the tab, a collection's items) | علامة مرجعية، المرجعيات |
| a bookmark in a printed mushaf | العلامة في المصحف المطبوع (not علامة مرجعية) |
| sample reading bookmark names | «الختمة»، «المراجعة» (the app's own suggestions) |
| a highlight, highlights (the thing, the section) | تحديد، تحديدات (the app's word; the section is **التحديدات**) |
| to highlight, highlighted (the action) | ظلِّل، تُظلَّل، تظليل، مظلَّلة: «ظلِّل الآية من جديد». The owner chose this verb for the app's own line under the section title, «ظلِّل الآيات بلون يميّزها في الصفحة.», and «حدّد الآية» reads as "select the ayah". Never حدّد for highlighting |
| the ayah that is playing, or that a link opened | مميزة بلون (not تحديد, not مظلَّلة) |
| select ayahs, the selected ayahs | اختيار، الآيات المختارة (تحديد is only a highlight; "set a number" is اضبط) |
| collection | مجموعة |
| sample collection names | «الأدعية»، «مراجعة الحفظ» |
| a group of mushafs | فئة (مجموعة is a collection) |
| a group of rows in Settings, a part of a list | قسم |
| note | ملاحظة |
| ayah, surah, juz’, page | آية، سورة، جزء، صفحة |
| an ayah reference | البقرة ٢:٢٥٥ (surah names without marks) |
| mushaf | مصحف |
| Arabic view, Translation view | وضع **عربي**، وضع **التفاسير والتراجم** (the app's labels under «وضع القراءة», both bold; not عرض المصحف or عرض التفسير) |
| reciter, recitation | قارئ، تلاوة |
| translation, tafsir | ترجمة، تفسير |
| theme, Appearance | سمة (the app's **السمات**)، **المظهر** |
| dark mode | المظهر الداكن |
| tap | اضغط على: «اضغط على **حذف**» |
| tap and hold | اضغط مطوّلًا على |
| swipe | اسحب |
| swipe across a row | اسحب الصف جانبًا |
| turn on, turn off; on, off | فعّل، عطّل؛ مفعّل، معطّل |
| a switch | مفتاح |
| the search key on the keyboard | زر البحث في لوحة المفاتيح |
| a panel that slides up (a sheet, the share sheet) | نافذة، نافذة المشاركة |
| a screen; a color's page | شاشة؛ شاشة اللون (صفحة is a page of the mushaf or a web page) |
| a field, the search field | حقل، حقل البحث |
| a small symbol in a row | رمز (أيقونة is only the app icon) |
| the X (the close button) | زر X |
| the back arrow | سهم الرجوع |
| the ribbon button | زر العلامة |
| the corner of the page | ركن الصفحة |
| the top bar, the audio bar | الشريط العلوي، شريط الصوت |
| the bars | «الشريط العلوي وشريط الصوت» at the first mention in a topic, then الشريطان |
| the audio options button (three sliders) | زر خيارات الصوت (ثلاثة منزلقات) |
| the account card | بطاقة الحساب |
| sign in, sign out | تسجيل الدخول، تسجيل الخروج |
| Quran ID | حساب قرآن |
| Quran.com | موقع قرآن (see "Product names in Arabic letters") |
| sync | مزامنة |
| download | تنزيل |
| device | «آيفون أو آيباد» at the first mention in a topic, then جهازك or الجهاز. Where the sentence needs a noun, «جهاز آيفون أو آيباد». "This device", next to other devices, is هذا الجهاز |
| a wide iPhone | آيفون عريض الشاشة |
| you have | لديك |
| Clear, Delete | امسح، حذف (never إزالة for Clear; it may stay in `keywords`) |
| Edit, Done (iPhone's own buttons) | **تعديل**، **تم** |
| Silent mode, Save to Files (iPhone's own words) | النمط الصامت، «حفظ في الملفات» |
| 10,000 characters | ١٠ آلاف حرف (words where digits read badly) |

"The ribbon button" is زر العلامة, not زر الشريط: شريط is already the word for a bar.

iPhone's own labels are Apple's Arabic, not ours. They are in the simulator runtimes, for example `UIKitCore.framework/ar.lproj/Localizable.strings` under `/Library/Developer/CoreSimulator/`: Edit is «تعديل» and Done is «تم» from iOS 17 to iOS 27.2. Look a label up there before you write it, and list it in `labels-other.txt`.

## How to write

- Modern Standard Arabic, plain and short. One instruction per sentence, in the imperative: اضغط، افتح، اختر.
- A title is a verbal noun, as Arabic documentation writes it: «تكبير الخط»، «اختيار القارئ»، «حفظ موضعك بعلامة موضع القراءة». Not an imperative. The words of a link to a topic are that topic's title, or a natural short form of it.
- No word for left or right. Say في الأعلى، في الأسفل، في أول الصف، في آخره. The one exception is «من اليسار إلى اليمين», only where English says left to right for the direction of a page turn.
- Numbers as the Arabic app shows them: ٣ علامات، الصفحة ٤٢، الآية ٢٥٥. Version numbers stay as they are: 3.1، iOS 18.
- Product names in Arabic letters: آيفون، آيباد، موقع قرآن. See the next section.
- Arabic punctuation: ، ؛ ؟ and «…» for quoted words. A label in a sentence or a caption is bold instead.
- No marks over letters except where a word would be misread (مطوّلًا، تلقائيًا).
- Describe a picture as the Arabic screen looks, with the app's Arabic labels. A label in a description goes in «…», tab and screen names too: تبويب «المرجعيات». Bold is for sentences and captions. The pictures are retaken in Arabic after the text.
- `keywords` are the words an Arabic reader types into search, with other common spellings and everyday words (علامة، فاصل، حفظ الصفحة). Keep an English word only when Arabic readers type it, such as bookmark or tafsir.

## Product names in Arabic letters

The owner's rule: an Arabic page uses Arabic letters only, product names too. It holds everywhere a reader reads: titles, answers, steps, notes, table cells, lead-ins, captions, picture descriptions, and the site's own words in `site.json`.

| Latin | Arabic | Note |
| --- | --- | --- |
| iPhone | آيفون | The app's own spelling. |
| iPad | آيباد | The app's own spelling. |
| Quran.com | موقع قرآن | The owner's choice, and the app's own words. A proper name without «ال», like «حساب قرآن» and «مؤسسة قرآن». |
| iCloud | آي كلاود | The app's own spelling. |
| Wi-Fi | واي فاي | The app's own spelling. «شبكة واي فاي» where the sentence needs a noun. |
| App Store | آب ستور | «متجر آب ستور» at the first mention. |
| Mac | ماك | |
| Apple | آبل | «حساب آبل». |
| Google Play | جوجل بلاي | «متجر جوجل بلاي». |
| Android | أندرويد | |
| TestFlight | تست فلايت | |
| Quran Foundation | مؤسسة قرآن | The app's own words. No Latin name after it. |
| iOS | iOS | Stays: Arabic settings screens show it in Latin. «iOS 18 وما قبله». |

Write a sentence, not a replaced word:

- A name takes no «ال» and joins the letter before it: «على آيفون وآيباد»، «مصمَّم لآيباد أو لآيفون عريض الشاشة».
- «موقع قرآن» is a proper name: it takes no «ال», and it is masculine. A preposition joins it or stands before it: «حسابك في موقع قرآن»، «لم يقبله موقع قرآن»، «تابعة لموقع قرآن»، «مع موقع قرآن». A page opens «في موقع قرآن», not «على». A second mention close by is «الموقع». After «تطبيق قرآن و», write «وموقع قرآن», never «موقع موقع قرآن».
- The app is «تطبيق قرآن», also a name without «ال», as the app's own Arabic strings call it: «في تطبيق قرآن», «لتطبيق قرآن». The bold label **القرآن**, the name under the app's icon and in the device's Settings, stays as the screen shows it.
- Where the reader has to know which site it is, give the address once in the topic, in code form: «موقع قرآن (`quran.com`)». The sign-in and delete-account topics do.

Latin letters stay in 5 places:

- **An exact label, in bold.** Bold follows the screen, and `bun run labels` checks it. The app's own Arabic labels have no Latin name since 29 December 2026: they say «موقع قرآن», as in **لم يقبل موقع قرآن التغييرات**. What stays Latin is a label the screen shows in Latin: the Contact Us form, which is in English, or **iCloud** in iPhone's Settings.
- **Words quoted from a screen or a picture, in «…».** «Game Center» and «iCloud» in a picture of iPhone's Settings, which shows them in Latin, or «oauth2.quran.foundation» in iPhone's sign-in message. A device that a picture shows is not a quote: «آيباد في الوضع الأفقي».
- **Addresses, code and file names:** anything in backticks, link targets, picture file names.
- **`iOS` and version numbers.**
- **`keywords`.** People also type the Latin names into search, and the sentences no longer have them. So the topic that is about the thing keeps the Latin spelling as a keyword, beside the Arabic one: `آيفون جديد, new iphone`, `واي فاي, wifi, wi-fi`. `test/questions.ar.json` has questions in both spellings.

`test/arabic-letters.test.ts` fails when one of these Latin names is outside those places. For a name that is not in the table, look for the app's own spelling in `Core/Localization/Sources/Resources/ar.lproj/Localizable.strings`, then add the name to the table and to the list in that test.
