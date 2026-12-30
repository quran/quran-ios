// The shapes shared by the parser, the checks, the page templates and the browser script.

export const TOPIC_TYPES = ['how', 'explain', 'fix', 'changed'] as const;
export type TopicType = (typeof TOPIC_TYPES)[number];

/** A picture or a clip. `file` is its name in the media release. A clip `x.mp4` needs a still `x-still.jpg`. */
export interface Media {
  file: string;
  alt: string;
  caption?: string;
  /** The end of a tall screenshot that matters. The page then shows only that end; a tap shows the whole picture. */
  focus?: Focus;
}

export const FOCUSES = ['top', 'bottom'] as const;
export type Focus = (typeof FOCUSES)[number];

export interface Step {
  text: string;
  media: Media[];
}

/** A line under "Good to know". A warning is drawn as a box, for something that cannot be undone. */
export interface Note extends Step {
  warning?: boolean;
}

/** The body of a topic is a list of blocks, shown in the order they are written. */
export type Block =
  | { kind: 'text'; text: string }
  | { kind: 'media'; items: Media[] }
  | { kind: 'table'; head: string[]; rows: string[][] }
  | { kind: 'steps'; numbered: boolean; items: Step[] }
  | { kind: 'warning'; text: string };

export interface Topic {
  /** The file name without `.md`. It is also the end of the topic's link. */
  id: string;
  title: string;
  type: TopicType;
  tags: string[];
  keywords: string[];
  related: string[];
  /** What the reader needs before the first step, by id, such as "internet". The sentences are in site.json. */
  needs: string[];
  /** The id of a screen map in site.json to draw under the answer. */
  map?: string;
  /** True until the steps were followed on a running app. The page then shows a Draft line. */
  draft: boolean;
  /** The first paragraph: one or two sentences that answer the title. */
  answer: string;
  blocks: Block[];
  /** The notes and warnings under "## Good to know". A note can have pictures, like a step. */
  know: Note[];
}

export interface Section {
  id: string;
  title: string;
  blurb: string;
  /** Topic ids, in the order the home page lists them. */
  topics: string[];
}

export interface Tag {
  id: string;
  title: string;
}

export interface MapSpot {
  x: number;
  y: number;
  label: string;
  /** What the control does, in a sentence. Shown where a topic draws the map. */
  does?: string;
  topics: string[];
}

/** A screenshot with numbered spots, each linking to topics. */
export interface ScreenMap {
  id: string;
  title: string;
  image: string;
  alt: string;
  spots: MapSpot[];
}

/** A language the help center is written in. English is the base; every other one translates it. */
export interface Lang {
  /** The language's code, such as "ar". It is also its folder in content/ and in the built site. */
  code: string;
  /** The language's own name, shown in the link that switches to it. */
  name: string;
  dir: 'ltr' | 'rtl';
}

export interface Site {
  name: string;
  /** Every language the site can be built in, by code. One is built when it is "en" or has a folder in content/. */
  languages: Record<string, Omit<Lang, 'code'>>;
  /** Where the help center is served, ending in a slash. A topic's link is this plus its id. */
  url: string;
  /** True when a build serves the site at an address it only stays at for a while. Search engines are kept out there. */
  temporary?: boolean;
  sections: Section[];
  tags: Tag[];
  popular: string[];
  maps: ScreenMap[];
  /** The Contact Us form. `appField` is the field the app fills with its version, device and iOS version. */
  contact: { form: string; appField: string };
  /** The app's id in the App Store. Safari on an iPhone uses it to offer the app at the top of a page. */
  appStoreId: string;
  /** The app's name as the App Store writes it. The page data of a topic says the topic is about this app. */
  appName: string;
  /** Who publishes the app. The footer of every page links the name to this address, and the page data names it. */
  publisher: { name: string; url: string };
  /**
   * The site's IndexNow key: any 8 to 128 letters, digits and hyphens. It is not a secret. The build writes it to
   * a file at the top of the hostname, which is how a search engine checks that a list of changed pages comes
   * from the site itself. See indexnow.ts.
   */
  indexNowKey?: string;
  /** What a topic can need before its first step: an id a topic's header names, and the sentence the page shows. */
  needs: Record<string, string>;
  /** Small pictures of the app's buttons that a sentence can show with {name}: the name and its file. */
  buttons: Record<string, string>;
  typeLabels: Record<TopicType, string>;
  /** Every sentence the pages themselves show, in one place for translators. */
  strings: Record<string, string>;
}

/** The colors an app icon lends the help pages, copied from the app's icon catalog. */
export interface Theme {
  id: string;
  name: string;
  icon: string;
  accent: { light: string; dark: string; onDark: string };
  /** The theme the pages are drawn in when the app names no icon. Its colors are the ones in styles.css. */
  default?: boolean;
}

export interface MediaFile {
  w: number;
  h: number;
  bytes: number;
  sha256: string;
}

export interface MediaManifest {
  /** The GitHub repository whose release holds the files, as owner/name. */
  repo: string;
  /** The release tag. */
  release: string;
  files: Record<string, MediaFile>;
}
