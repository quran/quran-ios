// Pictures and clips: a full-size view of a picture, and a play and pause button on each clip.

import { escapeHtml } from '../inline.ts';
import { words } from './dom.ts';

// ---- A tap on a picture shows it full size over the page. Without this script the tap opens the picture file.
const CLOSE = '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="m4 4 10 10M14 4 4 14"/></svg>';
let viewer: HTMLDialogElement | undefined;

function show(link: HTMLAnchorElement) {
  if (!viewer) {
    viewer = document.createElement('dialog');
    viewer.className = 'viewer';
    // The view itself takes the focus when it opens. Otherwise Safari puts a focus ring on the close button.
    viewer.tabIndex = -1;
    viewer.innerHTML = `<figure><div class="viewpic"><button type="button" class="viewclose" aria-label="${escapeHtml(words.close ?? '')}">${CLOSE}</button><img alt=""></div><figcaption></figcaption></figure>`;
    // A tap anywhere closes it: the picture, the dark area around it or the button.
    viewer.addEventListener('click', () => viewer?.close());
    document.body.append(viewer);
  }
  const small = link.querySelector('img');
  const large = viewer.querySelector('img')!;
  large.src = link.href;
  large.alt = small?.alt ?? '';
  if (small) {
    large.width = small.width;
    large.height = small.height;
    large.setAttribute('width', small.getAttribute('width') ?? '');
    large.setAttribute('height', small.getAttribute('height') ?? '');
  }
  const caption = viewer.querySelector('figcaption')!;
  caption.innerHTML = link.closest('figure')?.querySelector('figcaption')?.innerHTML ?? '';
  viewer.showModal();
  viewer.focus();
  // The picture takes all the height the caption leaves: the caption's own height, and the gap above it.
  viewer.style.setProperty('--cap', `${caption.offsetHeight ? caption.offsetHeight + 8 : 0}px`);
}

document.addEventListener('click', event => {
  const link = (event.target as Element).closest<HTMLAnchorElement>('a.zoom');
  // A click that asks for a new tab or window keeps doing that.
  if (!link || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || typeof HTMLDialogElement === 'undefined') return;
  event.preventDefault();
  show(link);
});

// ---- Clips. A clip plays while it is on screen, and a tap on it or on its button pauses and plays it. A clip
// the reader paused stays paused. The line under a clip shows how far it has played, and a drag along the line
// moves through the clip. For people who asked for less motion a clip waits for a tap and plays once.
const PLAY = '<svg width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><path fill="currentColor" d="M4.5 2.3v11.4a.6.6 0 0 0 .9.5l9-5.7a.6.6 0 0 0 0-1l-9-5.7a.6.6 0 0 0-.9.5Z"/></svg>';
const PAUSE = '<svg width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><path fill="currentColor" d="M3.5 2.5h3v11h-3zM9.5 2.5h3v11h-3z"/></svg>';

/** How finely the line under a clip can be dragged. */
const STEPS = 1000;
const lessMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
const waiting = new WeakSet<HTMLVideoElement>();
const watch =
  'IntersectionObserver' in window
    ? new IntersectionObserver(entries => {
        for (const entry of entries) {
          const clip = entry.target as HTMLVideoElement;
          if (!entry.isIntersecting) clip.pause();
          else if (!waiting.has(clip)) void clip.play().catch(() => {});
        }
      })
    : undefined;

for (const clip of document.querySelectorAll<HTMLVideoElement>('.clip video')) {
  clip.controls = false;
  if (lessMotion) {
    clip.loop = false;
    waiting.add(clip);
  }
  const button = document.createElement('button');
  button.type = 'button';
  button.className = 'clipbtn';
  // The slider comes before the line it lies over, so the line can show the slider's hover and focus.
  const seek = document.createElement('input');
  seek.type = 'range';
  seek.className = 'clipseek';
  seek.min = '0';
  seek.max = String(STEPS);
  seek.value = '0';
  seek.setAttribute('aria-label', words.seek ?? '');
  const bar = document.createElement('span');
  bar.className = 'clipbar';
  const line = bar.appendChild(document.createElement('i'));
  // The button and the line sit under the clip, so they never cover what the clip shows.
  const controls = document.createElement('div');
  controls.className = 'clipctl';
  const track = document.createElement('span');
  track.className = 'clipline';
  track.append(seek, bar);
  controls.append(button, track);
  clip.after(controls);
  const drawLine = (part: number) => (line.style.width = `${part * 100}%`);

  const draw = () => {
    button.innerHTML = clip.paused ? PLAY : PAUSE;
    button.setAttribute('aria-label', (clip.paused ? words.play : words.pause) ?? '');
  };
  const toggle = () => {
    if (clip.paused) {
      waiting.delete(clip);
      void clip.play().catch(() => {});
    } else {
      waiting.add(clip);
      clip.pause();
    }
  };
  button.addEventListener('click', toggle);
  clip.addEventListener('click', toggle);
  clip.addEventListener('play', draw);
  clip.addEventListener('pause', draw);
  clip.addEventListener('ended', () => waiting.add(clip));
  clip.addEventListener('timeupdate', () => {
    const part = clip.duration ? clip.currentTime / clip.duration : 0;
    drawLine(part);
    if (!seek.matches(':active')) seek.value = String(Math.round(part * STEPS));
  });
  seek.addEventListener('input', () => {
    const part = Number(seek.value) / STEPS;
    drawLine(part);
    // Before the clip's length is known there is nowhere to move to.
    if (clip.duration) clip.currentTime = part * clip.duration;
  });
  draw();
  watch?.observe(clip);
}
