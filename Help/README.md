# Help center

Short help topics for the Quran app on iPhone and iPad. Each topic answers one thing a person is trying to do, and has a link the team can paste into a reply: `https://ios.quran.app/help/<topic>`.

The site is live at https://ios.quran.app/help/. It is still hidden from search engines; see Hosting.

Topics are Markdown files. A build turns them into plain web pages: one page per topic, a home page with search, and nothing that needs a server.

```sh
cd Help
bun install
bun run media pull     # download the pictures (once, and after media.json changes)
bun run build          # writes Help/dist
bun run preview        # http://localhost:4173/help/
bun run check          # types, tests, labels, and a build without pictures (into .check, not dist)
```

## What is where

| Path | What it holds |
| --- | --- |
| `content/topics/<id>.md` | One topic. The file name is the end of its link. |
| `content/site.json` | Sections and the order of their topics, tags, the "Most asked" list, the screen maps, and every sentence the pages themselves show. |
| `content/themes.json` | The colors and the icon each app icon lends the pages. |
| `content/labels-other.txt` | Bold labels that are not the app's own: iPhone's labels, the Contact Us form. |
| `cloudflare.config.ts` | How the site is hosted. See Hosting below. |
| `static/` | Small files that live in git and are served under `assets/`: the favicons, the picture a shared link shows (`card.jpg`, drawn from `src/card.html`), and the font with its license. |
| `media.json` | The pictures and clips: which GitHub Release holds them, and each file's size and checksum. |
| `src/` | The build, in TypeScript. `src/client/` is the one script a reader's browser runs: search, the full-size view of a picture, the clips' play button and the share button. |
| `content/<code>/` | A translation: its `site.json`, `topics/` and `labels-other.txt`. See Languages below. |
| `test/` | Tests, and `questions.json`: real questions from Contact Us with the topic each should find. |

## Writing a topic

```markdown
---
title: Repeat ayahs to memorize them
type: how
tags: audio, memorization
keywords: hifz, loop, repeat verses
related: audio-options, play-from-ayah
---

Tap and hold an ayah, then tap **Repeat** to play the ayah again and again.

For a set number of repeats, follow these steps.

1. Tap the audio options button (three sliders) at the end of the audio bar.
   ![Page 604 with the audio bar showing a play button and the audio options button.](repeat-ayahs-2.jpg)
2. Tap **From** and choose the surah and ayah where you start.

## Good to know

- The counts you set stay for the next time you play.
```

**The header** has `title`, `type` (`how`, `explain`, `fix` or `changed`) and `tags`. `keywords` are words people search for that the topic itself does not use. `related` lists other topics by file name. `needs` says what the reader must have before step 1: `internet`, `download` (a connection for a download) or `account` (a Quran ID), and the page shows a quiet line for each under the answer; the sentences are under `needs` in `content/site.json`. `map` names a screen map from `content/site.json`, such as `map: page`, and the page draws that numbered picture under the answer with a line for each number that says what the control does (the `does` text of each spot). `draft: true` shows a Draft line until someone has followed the steps on a running app.

**The first paragraph is the answer.** It should work alone: a person who reads nothing else can still do the thing.

**After that, the page shows blocks in the order you write them:**

- A paragraph.
- Pictures. Lines that follow each other sit side by side on a wide screen. On a phone they are one row that the reader swipes, and 2 pictures on lines of their own stay side by side. A tap on a picture shows it full size.
- A table. On a phone, a table of 3 columns or more is drawn as 1 card per row: the first cell is the card's title, and each other cell shows its column heading as a small label. So the first column names the thing, and every heading is short.
- A numbered list for steps. A picture indented under a step belongs to that step and lines up with its text.
- A bulleted list for alternatives: ways to do something, where the order does not matter.
- A warning: a line `> [!WARNING]`, then the warning on the next line after `> `. The page draws a box, and so does GitHub's preview. Use it only where the reader can lose something for good: writing that has not synced, or a collection and its list. Something the reader can do again with a tap, or download again, is a note under `## Good to know`, not a warning. Do not indent it under a step. Put it before or after the steps, because steps that follow a warning start again from 1.
- `## Good to know`, last, with a bulleted list of notes. It is the only heading a topic can have. A picture that shows what a note says goes under that note, indented, the same way as under a step. A warning can sit between the notes, with an empty line before and after it.

**Inside a sentence:**

| You write | It means |
| --- | --- |
| `**Sync now**` | The exact words on a button or a screen. Nothing else is bold. |
| `` `2:255` `` | Something the reader types, or a link. |
| `_To download:_` | A lead-in, only at the start of a step or a line. |
| `[Something is not syncing](not-syncing.md)` | A link to another topic, by its file name. The build fails when that topic does not exist. |
| `[Quran.com](https://quran.com)` | A link to a web page. The address starts with `https://`. |
| `the ribbon button {ribbon}` | A small picture of that button, after the words that name it. The names are under `buttons` in `content/site.json`. |

Keep the words when you add a button picture: the picture helps a reader who cannot read the words well, and the words are what a screen reader and a translator get. Use it once in a step or an answer, where the sentence tells the reader to tap that button. Do not add one after **•••** or (▶), which already show the button.

Write a link where a sentence sends the reader to another topic, in place of the topic's name in quotation marks. The first cell of a table row can be a link. A link in the answer shows as plain words in lists, because a whole row there is already a link.

**A picture line** is `![what the picture shows](file.jpg)`, or `![what it shows](file.jpg "A caption under the picture.")`. A picture alone under a step or a note needs a caption only when the sentence above it does not already say what the picture shows. Pictures side by side each need a short caption that says which picture is which, and the build says so when one is missing. Put them in the order the sentence above names them. The description is for people who cannot see the picture, so write what is on the screen. **Picture focus.** Most pictures are a whole screen, and the part that matters is often one button at the top or one message at the bottom. Add `#top` or `#bottom` after the file name, as in `![what it shows](file.jpg#top "caption")`, and the page shows only that end of the screenshot in a short frame; a tap still shows the whole picture. Use it only when everything the sentence points at is inside that end. Pictures that sit side by side read best with the same focus.

A clip is the same line with an `.mp4` file; it needs a still picture named `<clip>-still.jpg`. A clip plays while it is on screen and has a button to pause it, and a drag along the line under it moves through it. For a reader who asked their device for less motion, it waits for a tap and plays once.

**Then list the topic** in a section in `content/site.json`. The build says so if you forget. Add the questions a person would type to `test/questions.json`, so search keeps finding the topic.

**When a feature changes for people who already use it,** write a topic with `type: changed` that says where each old thing went, such as `bookmarks-in-3-1`.

**To remove a topic,** delete its file and its entry in `content/site.json`, and remove the links and `related` lines in other topics that point to it. The build fails while one is left. Its address then shows the page for a missing address.

### Wording

The topics are read on a phone, often through machine translation, and will be translated.

- Use the app's own label, in bold, and no other name for it. `bun run labels` fails when a bold label is not in the app's English strings.
- Describe an icon in plain words and do not make it bold: "the ribbon button", "the play button (▶)", "the audio options button (three sliders)".
- "Tap and hold", never "long-press". No "left" or "right": the layout flips in Arabic.
- Digits for numbers. No contractions. "Such as", not "like". No comma before the last "and" in a list.
- One name per thing: "reading bookmark", "Arabic view", "Translation view", "the audio bar", "the account card".
- Follow the steps on a running app before you remove `draft: true`.

## Languages

English is the base. Another language is a folder in `content/` named by its code, such as `content/ar`, with its own `site.json` (the site's words), `topics/` (one file per English topic, with the same file name) and `labels-other.txt`. `content/ar/README.md` is the guide for Arabic. A language is listed under `languages` in `content/site.json` with its own name and its direction.

- **Addresses.** English pages are at `/help/<topic>`, and a translation's at `/help/<code>/<topic>`. Pictures, styles and the script are shared. Every page links to the same page in the other languages.
- **A translation keeps everything but the words.** Same header ids, same blocks in the same order, same steps, pictures, links and button pictures. The build fails where one differs, so a change to an English topic has to be made in each translation too.
- **Bold labels** are checked against the app's strings in that language (`<code>.lproj`).
- **Pictures.** A translation names the same picture files as English. When the media list has the file with the language's code in front, such as `ar-sign-in-1.jpg`, that one is shown; otherwise the English picture is. So pictures can be retaken in a language a few at a time.
- **Search** reads Arabic with one spelling per letter and without marks or the leading article.
- **Product names.** Arabic pages write them in Arabic letters: آيفون, آيباد, موقع القرآن for Quran.com. `content/ar/README.md` has the table and the places where Latin letters stay, and `test/arabic-letters.test.ts` checks it.

```sh
bun run translation ar sign-in         # is this topic well formed, and does it still match English?
bun run labels -- --terms ar sign-in   # the app's own Arabic for each bold label of the English topic
```

## Pictures and clips

Pictures are not in git: every re-record would add about 25 MB to the history, and Xcode downloads this whole repository as a package. They are files in a GitHub Release of this repository, and `media.json` lists each file with its size and checksum.

```sh
bun run media add <files or folders>   # copy new pictures into Help/.media and list them in media.json
bun run media check                    # compare Help/.media with media.json, and list unused files
bun run media push                     # say what the release lacks
bun run media push --yes               # create the release if needed and upload
bun run media pull                     # download what media.json lists
```

To add a picture: take it, run `media add`, name it in a topic, run `media push --yes`, and commit `media.json` with the topic. For a re-record of everything, change `release` in `media.json` to a new tag, such as `help-media-3.2.0`, so the old release keeps serving older builds.

**Never change a picture or a clip in place.** Browsers keep them for a year, so a reader who has the old picture would go on seeing it. A changed picture gets a new name, such as `sign-in-1-v2.jpg`: add it with `media add`, point the topics at the new name, and take the old name's line out of `media.json`. `media add` refuses a file that would change the contents of a name `media.json` already lists, and says so. A re-record of everything follows the same rule: new names. A topic names the same file in every language, so a picture that is taken again in one language only still needs the new name in both: add the other language's picture again under its new name.

The build copies the pictures into `dist/img`, so readers load them from the help host, never from GitHub.

A page names a picture with the start of its checksum after the name, such as `sign-in-1.jpg?v=9f4698da`. The checksum is the one in `media.json`. This is a second safeguard, not the rule: if a picture is changed in place by mistake, its address still changes, and browsers load the new one. See "What a browser keeps" under Hosting.

All pictures come from one build of the app: one iPhone size, English, light appearance, with a red box on the control a step names. No picture shows a real account name or email.

## Colors, app icons, light and dark

The page, card and text colors are plain neutrals: an off-white page with white cards and hairlines, and in dark a black page with near-black cards. They are at the top of `src/styles.css`. The only color on a page is the app icon's accent, which is also the color of selected text. A warning box is the exception: it is amber under every icon.

Each app icon lends one accent, used the way the app uses it: for step numbers, lead-ins, filled buttons and the focus ring. `content/themes.json` holds each icon's id, picture and three colors: `light` is the accent in light, `dark` the accent in dark, and `onDark` the color of text drawn on the dark accent. They mirror the app's icon catalog; when an icon is added there, add it here and add its picture with `media add`.

A reader who opens help inside the app sees their own icon's accent. The app adds `?icon=<id>` to the address, such as `?icon=teal-white`; the page then uses that icon's colors and shows the icon in the top bar, and keeps doing so while the reader moves between pages. A link opened anywhere else uses the default, Navy & Gold. The copied link never carries the icon.

The pages follow the device's light or dark setting. The switch in the footer overrides that and is remembered on the device. The app can also pass `?theme=light`, `?theme=dark` or `?theme=auto`, which lasts for the visit.

## The end of a page, and writing to us

Every topic ends with Related, its tags, and a line that links straight to the Contact Us form. The form's address is `contact.form` in `content/site.json`. These three sit after the topic, outside its `<article>`, so a search engine does not quote another topic's answer as this one's.

The last line says one thing more in a browser, and another inside the app: `stuckWeb` says where the form is in the app, and `stuckApp` says the form already includes the app version and device. That second sentence is true only inside the app, so it is not in the page's text. It waits in an attribute, and the stylesheet draws it in place of the first when the page is inside the app. It is plain words: no bold label and no link.

The app fills one field of that form with its version, device and iOS version. A web page cannot know those. When the app opens a help page it can pass them as `?app=<the same text>`; the page keeps them for the visit and adds them to every link to the form. `contact.appField` names the form field.

The button beside the breadcrumb copies the topic's link, at the host where the reader has the page open and without what the app added to the address. On a phone it opens the share sheet.

## Search

Every page has a search field in its top bar, which grows in place when it gets the cursor and lists the results under it. The home page has a large search box of its own, so its bar has none. Search runs in the reader's browser over `assets/search.json`, which the build writes. Words in the title and the keywords count most. A misspelled word stands for the known word closest to it: 1 wrong letter, or 2 in a word of 8 letters or more. A search that finds nothing shows the most asked topics and a link to the Contact Us form. `test/questions.json` holds real questions with the topic each should find; when a title changes and a question stops finding its topic, add the missing word to that topic's `keywords`.

**Search from the app.** The Help screen in the app has its own search bar. It opens pages with `?search=app`, which lasts for the visit: the page then shows no search field of its own. The app passes what is typed to `window.helpSearch(text)`. The results take the place of the page as a list, and an empty text puts the page back where the reader was. A released app keeps calling that function, so keep its name and what it does. An app that finds no such function on a page shows no search bar.

## Search engines and shared links

Every page has a title, a description (the topic's answer), its one address (`rel="canonical"`), and the tags a shared link's preview is built from. The preview picture is the same for every page: `static/card.jpg`. `sitemap.xml` lists the home page and every topic, and `robots.txt` at the top of the hostname points to it. A topic with `draft: true` and the page for a missing address ask search engines not to list them. The page for a missing address names no address of its own: it has no `rel="canonical"` and no links to itself in other languages. The font is served with the site, so a page asks no other host for anything. On an iPhone, Safari shows a bar at the top that offers the app; the app's App Store id is `appStoreId` in `content/site.json`.

**Which app.** There are many apps called Quran, so every page says which one it is about. A topic's title ends with the words people search for, "Quran for iPhone help" (`titleSuffix` under `strings`), not with the site's name. The footer of every page names the app and who publishes it, and links both: the App Store page comes from `appStoreId` and the publisher from `publisher` in `content/site.json`.

**Page data.** A page carries blocks of JSON that tell a search engine what the page is, in schema.org's words. A topic has two. One says where it sits in the site (Help, its section, the topic), which search engines show as a path. The other is an `Article` with its title, its answer, its language, its address, the date it was updated, the publisher, and what it is about: the app, by its App Store name (`appName` in `content/site.json`) and its App Store page. The English home page has a `WebSite` block with the site's name and the hostname as a second name, so that a search engine shows "Quran iOS help" above a result and not the name of `quran.app`. Google reads that name only from the home page of a hostname, which is where `/` leads. These blocks win no special look in search results. They say which app and which publisher in a form that machines read without guessing.

**When a topic was updated.** A topic ends with a quiet line, "Updated 29 December 2026". The date is the last commit that touched the topic's own file, so an English topic and its translation each have their own. The same date is in `sitemap.xml`, which is how a search engine chooses what to read again. The home page's date is the newest of its topics' and of `site.json`. The build reads the dates from git (`src/dates.ts`). Where git cannot say, there is no date and nothing fails: a file that was never committed, a folder that is not a git repository, and a shallow clone, where the one commit git has seems to have written every file. A wrong date is worse than none, because a search engine that sees every page change on every build stops reading the dates. So CI fetches the whole history (`fetch-depth: 0` in `.github/workflows/help.yml`).

**Telling search engines what changed.** After a deploy, CI sends one request to IndexNow (indexnow.org) with the addresses of the pages that are new, changed or gone. IndexNow passes the list on to Bing, Yandex, Naver, Seznam and others, which then read those pages within minutes. Google does not take part; it reads `sitemap.xml`. IndexNow asks for changed pages only. So what is sent is the difference between the sitemap that was live before the deploy and the one just built, by each page's date, and a deploy that changed no topic sends nothing. The deploy that lets search engines in sends every page: the live site was hidden before it. The key is `indexNowKey` in `content/site.json`. It is not a secret: the build writes it to a file at the top of the hostname, and IndexNow reads that file to check that the list comes from the site itself. A request that fails does not fail the deploy.

Nothing is sent for a site that search engines are kept out of. The command checks that three times: it is not run with `HELP_URL`, the built folder is not a hidden build (it has the key file, and its pages do not say `noindex`), and the live site serves the key file. Nothing is sent either when the live site could not be read before the deploy, because what changed is then not known; the sitemap still carries the dates. A send uses up what was noted, so run `note` again before the next deploy.

```sh
bun run indexnow note     # before a deploy: note what is live now
bun run indexnow          # say what would be sent; sends nothing
bun run indexnow --send   # after a deploy: send the addresses that changed
```

**Left out on purpose.** No HowTo or FAQ page data: Google stopped showing both. No `llms.txt` and no Markdown copy of each page: Google says it ignores them, and the pages are already plain HTML that needs no script. No line for each AI crawler in `robots.txt`: `User-agent: *` already lets them all in. No keywords tag.

## Hosting

The site is a Cloudflare Worker that serves the files in `dist/` and runs no code. `cloudflare.config.ts` holds its settings: the Worker's name and the hostname. The hostname and the path come from `"url"` in `content/site.json`, so the address is written in one place.

**Where the site is now.** The help center answers at its own address, https://ios.quran.app/help/. The Worker is in the Cloudflare account that holds the `quran.app` zone, with `ios.quran.app` as its own domain. It is still hidden from search engines there. It was built with `HELP_URL` set to that same address, and a build with `HELP_URL` treats its address as one that will go away. Hidden means four things: every page says `noindex`, `robots.txt` says `Disallow: /`, there is no IndexNow key file, and nothing is sent to search engines. Hiding ends with a build and a deploy without `HELP_URL`. That is a separate step, for when the site is ready to be found.

CI has not moved yet. A push to `main` still deploys to the review site, through the repository variable `HELP_URL`. So `ios.quran.app` is deployed by hand for now; see "To deploy by hand" below.

`dist/` mirrors the addresses. With the path `/help/`, the home page is `dist/help/index.html` and a topic is `dist/help/<id>.html`, served as `/help/<id>` with no slash at the end. The host sends the other spelling of an address to the right one: `/help` to `/help/`, and `/help/<id>/` to `/help/<id>`. Beside `dist/help/` are the files for the whole hostname: `robots.txt`, `favicon.ico`, a page for addresses that do not exist, `_redirects`, which sends `/` to `/help/`, and `_headers`. `bun run preview` follows the same rules.

**What a browser keeps.** The host sends every file with `Cache-Control: public, max-age=0, must-revalidate`: a browser keeps the file and asks the host whether it changed before each use. `_headers` is a list of addresses and the headers the host adds to them; the host reads it and does not serve it. The build writes it (`src/headers.ts`) with two kinds of rule:

- Pictures and clips (`/help/img/*`) and the fonts (`/help/assets/fonts/*.woff2`) get `Cache-Control: public, max-age=31536000, immutable`: a browser keeps them for a year and does not ask again. That is safe because a picture, a clip or a font is never changed in place: a changed file gets a new name. For a picture or a clip, see "Pictures and clips". A changed font goes into `static/fonts` under a new name, and `src/styles.css` and the font line in `src/render.ts` name it. As a second safeguard, not the rule, the build adds `?v=` and the start of the file's checksum to each address, in the pages and in the stylesheet, so a file that was changed in place by mistake still gets a new address.
- `search.json`, in each language, gets `X-Robots-Tag: noindex`. It holds every topic's text a second time, and a search engine should list the pages, not that file.

The pages, `search.json`, the stylesheet and the script keep the host's own header, because their addresses stay the same when they change. Do not give them a long life unless the build also gives them an address that changes.

The host adds a rule's headers to every answer at a matching address, also to the page for an address that does not exist. So an address under `/help/img/` that has no file is remembered as missing for a year by the browser that asked. No page names such an address: the build fails when a picture a topic names is not there.

```sh
bun run deploy:check   # checks the settings and the built files; uploads nothing, needs no account
bun run deploy         # uploads dist/ and makes it live
```

To show the site at a temporary address, such as a Worker's own `workers.dev` address or a hostname in another account, set `HELP_URL` for the build and the deploy: `HELP_URL=https://<worker>.<subdomain>.workers.dev/help/ bun run build`, then the same for `bun run deploy`, with `CLOUDFLARE_ACCOUNT_ID` set to that account. The pages then use that address for links and previews, and ask search engines to stay out, because the address will go away. `HELP_URL` can also name the site's own address: the site is then at its address, and hidden. The first deploy to a new account prints the address; build and deploy again with it.

Deploys happen in CI: a push to `main` that changes `Help/` runs the checks, downloads the pictures, builds, and deploys. When the site is built for its own address, with no `HELP_URL`, CI then tells IndexNow which pages changed. The deploy step reads two repository secrets, `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`, and the repository variable `HELP_URL` when the site is at a temporary address. The token needs to edit Workers and DNS records for the zone of the hostname, and nothing else.

To deploy by hand, sign in with `bunx cf auth login` and run `bun run build && bun run deploy`. While the site is hidden, set `HELP_URL=https://ios.quran.app/help/` for both commands. The `cf` tool runs on Node.js, not Bun, so both have to be installed.

## Not done yet

- The site is live at its own address, `https://ios.quran.app/help/`, and still hidden from search engines. Hosting says what hidden means and how it ends.
- CI still deploys to the review site. `ios.quran.app` is deployed by hand until the repository variable `HELP_URL` is removed and the two Cloudflare secrets are those of the account that holds the `quran.app` zone.
- Before the site is opened to search engines: check that Cloudflare does not block search engines' and AI assistants' crawlers for the `quran.app` zone. After it is opened: add the site and its sitemap to Google Search Console and Bing Webmaster Tools, and link to it from the App Store page, Quran.com and this repository's README. Until something links to the site, search engines find it slowly.
- The page data was checked by reading schema.org and Google's documentation. It has not been run through Google's Rich Results Test, which needs pages that Google can reach.
- The host does not answer requests for part of a file. Clips still played and could be moved through in Safari on an iPhone simulator.
- The app opens the help center from Settings only; no screen links to the page about itself yet.
- 15 pictures on Arabic pages are still the English ones: those that need a signed-in app, an iPad or version 3.0, the Diagnostics screen and the Contact Us form.
