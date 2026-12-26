# D43 — Dock / activation-policy switch: proof

Date: 2026-12-26 · macOS 27.2.1 (build 26B131) · maintainer-directed acceptance.

> **This proof covers the earlier model**, in which the Dock icon came and went
> with a Ledger window opened on demand. D43 was revised later the same day: a
> manual launch opens the window, and Launch at Login stays in the menu bar. That
> isn't covered here, and none of the on-screen checks below were ticked. The
> current checklist is in `docs/handoff.md`.

**Decision enacted:** while a Ledger window is open, Muninn is a regular Dock app
(Dock icon + app menu); when the last Ledger window closes it returns to a
menu-bar-only accessory. Closing the book never stops the keeper. ⌘Q closes the
window, ⌥⌘Q (and the menu bar menu) quits Muninn. Dock-while-open, per the D43
leaning; "Keep in Dock" is not built (deferred).

Implementation: `apps/muninn-menubar/Sources/LedgerWindowController.swift`
(`enterLedgerMode` / `leaveLedgerMode`, `makeMenu`), opened from the menu bar
item and ⌘⌥L (`HotKeyManager`).

## Automated evidence

1. **The activation-policy API transitions** (`muninn-ledger --selftest-policy`).
   `NSApplication.ActivationPolicy`: regular=0, accessory=1, prohibited=2.

   ```
   initial: policy=2
   set .accessory -> ok=true
   accessory: policy=1
   set .regular   -> ok=true
   regular: policy=0
   set .accessory -> ok=true
   accessory: policy=1
   ```

   `.accessory ⇄ .regular` both succeed on macOS 27.2.1. (initial=2 is before the
   run loop starts; irrelevant to the live switch.)

2. **The ⌘Q / ⌥⌘Q / ⌘W wiring** — `LedgerWiringTests`
   (`theLedgerMenuClosesTheBookOnCommandQAndQuitsOnOptionCommandQ`): ⌘Q →
   `performClose:` (close the book), ⌥⌘Q → `terminate:` (quit Muninn), ⌘W →
   `performClose:`. Passes in `scripts/check.sh`.

## On-screen verification (maintainer, macOS 27)

To be ticked by the maintainer running the rebuilt `Muninn.app`:

- [ ] Opening the Ledger (menu item or ⌘⌥L) makes a Dock icon appear.
- [ ] The menu bar raven stays throughout; recording continues.
- [ ] ⌘Tab shows Muninn while the Ledger is open.
- [ ] Closing the window (red button / ⌘W / ⌘Q) removes the Dock icon and keeps
      the keeper running (icon still in the menu bar, recording).
- [ ] ⌘Q closes only the window; ⌥⌘Q (or the menu bar menu → Quit Muninn) quits.
- [ ] Reopening after a close works.

Note: the raw automated output above is kept as the executed evidence (AGENTS.md:
evidence comes from execution). The visual Dock/⌘Tab behaviour follows from
`.regular` and is confirmed by the checklist.
