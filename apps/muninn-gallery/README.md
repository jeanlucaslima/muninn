# Muninn design gallery

An internal tool for reviewing Muninn's UI. It's a native SwiftUI window that
runs the **production** panel and first-run views (`packages/MuninnUI`) on
synthetic data, with light and dark side by side. It also holds the
scratched-raven icon exploration (`docs/brand.md`).

- It never starts `muninnd`, opens a history database or touches the
  clipboard. The panel's backend is `SyntheticBackend`, an in-memory list, and
  the first-run options call fakes.
- It's debug-only: a release build of this target prints a message and exits,
  and `scripts/build-app.sh` never bundles it.

```bash
swift run muninn-gallery                     # open the gallery
swift run muninn-gallery --export /tmp/g     # write every state and icon sheet as PNG, then quit
```

In the window:
- Pick a state in the sidebar. Click into either panel to type, use ↑↓,
  Return, Esc, ⌘P, ⌘⌫ and ⇧⌘P. **Reset** puts the state back.
- **Save PNGs** (⌘S) writes the two panels, as they are now, to
  `~/Pictures/Muninn Gallery/` and shows them in Finder.
- **Scratched raven** has three app-icon variations (at 192 pt down to
  16 pt), the four menu bar states in a mock menu bar, and their @1x/@2x pixel
  grids. Its toggle puts the four states in the real menu bar as template
  images.
- An orange triangle in the sidebar marks a state with a known gap; the gap is
  described at the top of its page.

Adding a state: add a `PanelScenario` or `SetupScenario` in
`Sources/Scenarios.swift`. Panel states are driven only by `SyntheticConfig`
(items, paused, helper up/down/starting, failing actions) and an optional
search query.
