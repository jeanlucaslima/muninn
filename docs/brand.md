# Muninn — Brand

Companion to `docs/designs/muninn-v2.md` (§4.17). A separate track (D24); it doesn't block engineering gates.


Muninn has **two ravens**, one per medium:

| Raven | Medium | Source |
|---|---|---|
| **Scratched raven** | the **app icon** and the **menu bar icon**, plus artwork derived from them (first run, *About*, empty and paused states — including the Ledger window, `docs/designs/keepers-ledger.md`) | original scratchboard illustration, `design/brand/` |
| **ASCII raven** | the **terminal** only | `muninn.md` (kept as is); a compact variant for `muninn --version` / `muninn help` on a TTY, worked on separately |

## The scratched raven

- **Style:** scratchboard. Light strokes are scratched out of a dark ground, so the raven appears as if cut into ink. The strokes are rough and hand-made but intentional, never noisy.
- **Recognizable before it's detailed.** The silhouette alone (head, beak, folded wing) must read as a raven. Scratches add character on top and never carry the shape.
- **Original artwork,** drawn for Muninn and not traced from existing raven logos or illustrations.

## App icon

- **The keeper (chosen 2026-11-21):** the raven holds a key in its beak. It keeps your clipboard, and the key says it's kept safe.
- **The full illustration:** an ink raven in front of a scratched, moonlit ground, with bone-white strokes, a bone key hanging from the beak, and one red accent: the eye (`eye red`).
- **Built as layers** (ink ground, raven body, scratch strokes, eye) in Icon Composer's `.icon` format. macOS then renders the **default, dark, tinted and clear** appearances from one source, instead of us hand-making each variant. *(confirm the format and appearances with the Xcode 27.2 toolchain in gate C)*
- **Tested at every size it ships:** 1024 down to 16 px. Below ~64 px, fine scratches are dropped from the export and only the major strokes remain. That's a separate hand-tuned small-size layer, not a downscale.

## Menu bar icon

The hardest constraint: about **18×18 pt** (36×36 px @2x), monochrome, rendered by the system as a **template image** so it follows light/dark menu bars and highlight states automatically.

- **The same raven, reduced.** A solid raven silhouette with **2–3 scratch cuts** as negative space (one across the wing, one at the neck, the eye as a cut). The cuts are what make it *the scratched raven* and not a generic bird, so they're drawn on the pixel grid at @1x and @2x and never scaled down from the app icon.
- **The keeper with the key in its beak, in one pose; the eye is the status light** (revised 2026-11-21, replacing states by pose). The eye changes colour *and* shape, so the state doesn't depend on seeing red:

  | State | Eye |
  |---|---|
  | Recording | open, red |
  | Paused | shut (a slit) |
  | Clipboard access not granted (§4.16) | empty |
  | Needs attention: flood pause, limits hit, approval waiting | wider, amber |

  Four states, deliberately. Every state has an accessibility label and a matching line in the menu, so the icon never carries meaning alone.
- **Not a template image.** Template images are single-colour, and the eye is red. The app ships a light-menu-bar and a dark-menu-bar version (body near-black or white) and swaps them when the status item's appearance changes. Trade-off, accepted: macOS no longer adapts the icon itself (Increase Contrast, tinting), so both versions are checked by hand.
- A red dot in the menu bar resembles the system's camera and screen-recording indicators. That's intended here, because Muninn *is* recording, but watch for confusion in early feedback.
- **Acceptance:** recognizable on a crowded menu bar, in light and dark, on a 1× external display and a 2× Retina display, and in the highlighted (clicked) state.

## Palette

Semantic tokens. Dark mode is the scratchboard (bone on ink); light mode is the banner (ink on paper).

| Token | Use |
|---|---|
| `ink` | ground: the icon, and the Ledger window in dark mode |
| `surface` | raised panes, rows and the reader on `ink` |
| `border` | hairlines, episode rules, dividers |
| `bone` | scratches; text and illustration ground on `ink` |
| `eye` | the keeper's eye — app icon, recording state in the menu bar, the Ledger's recording indicator. **The only red.** |
| `ember` | attention state (the wide amber eye), protected badge |

### Dark mode — first concrete values (2026-12-25)

The starting palette for the Ledger's dark mode. Tune against the real window.

| Token | Hex |
|---|---|
| `ink` | `#171716` |
| `surface` | `#232321` |
| `border` | `#373735` |
| `bone` | `#E9E4D8` |
| `eye` | `#D93D22` |
| `ember` | `#D9922D` *(provisional — amber not yet chosen)* |

**Light mode** (ink on paper): concrete values TBD — derive from `docs/assets/banner.png`.

The app UI otherwise uses native controls, SF Pro and SF Mono, and system semantic colors, so it respects Increase Contrast and the user's accent color. The character lives in the two icons and the Ledger's closed-book moments, not in custom widgets. The raven never appears in result rows — neither the panel's nor the Ledger's.

## Assets

- `design/brand/`: vector sources for the app icon layers, the menu bar icon (all 4 states, @1x and @2x pixel-fit), and the derived first-run, *About* and empty-state artwork.
- `App/`: the `.icon` app icon and the menu bar template images.
- `docs/` or CLI resources: the terminal ASCII raven variants.

