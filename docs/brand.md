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

The hardest constraint: about **18×18 pt** (36×36 px @2x), one colour, rendered by the system as a **template image**.

- **The banner's raven as a silhouette (chosen 2026-12-29).** Head, beak, throat feathers and shoulder, with the key hanging from the beak and its cross-shaped bit pointing outward. The outline is traced from `docs/assets/banner-4k.png`, so the menu bar, the app icon and the banner show the same bird. No feather scratches: at this size they turn to noise.
- **One colour, no red.** This replaces the red-eyed mark of 2026-11-21. That one couldn't be a template image, so macOS left it bright white on a display that wasn't in use, beside dimmed neighbours. The red eye stays in the app icon, the banner and the Ledger.
- **The eye is hollow, and has two states:**

  | Eye | Meaning |
  |---|---|
  | Open | Recording |
  | Shut (a slit) | Not recording: paused, clipboard access not granted (§4.16), or the helper isn't responding |

  Only two, deliberately: the tooltip, the accessibility label and the first line of the menu say which one it is. Trade-off, accepted: a problem looks the same as a chosen pause until you point at the icon.
- **Two drawings.** @2x is the traced outline. @1x is a hand-placed pixel grid with a simpler key, because the outline is too fine for it.
- **Source:** `packages/MuninnUI/Sources/Brand/KeeperMark.swift`; see every state in `swift run muninn-gallery`.
- **Acceptance:** recognizable on a crowded menu bar, in light and dark, on a 1× external display and a 2× Retina display, dimmed on a display that isn't in use, and in the highlighted (clicked) state.

## Palette

Semantic tokens. Dark mode is the scratchboard (bone on ink); light mode is the banner (ink on paper).

| Token | Use |
|---|---|
| `ink` | ground: the icon, and the Ledger window in dark mode |
| `surface` | raised panes, rows and the reader on `ink` |
| `border` | hairlines, episode rules, dividers |
| `bone` | scratches; text and illustration ground on `ink` |
| `eye` | the keeper's eye — app icon and the Ledger's recording indicator, not the menu bar. **The only red.** |
| `ember` | attention state (not in the menu bar), protected badge |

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

- `design/brand/`: vector sources for the app icon layers and the derived first-run, *About* and empty-state artwork.
- `App/`: the `.icon` app icon.
- `packages/MuninnUI/Sources/Brand/KeeperMark.swift`: the menu bar icon, drawn in code.
- `docs/` or CLI resources: the terminal ASCII raven variants.

