# PL-5 — What the two looks taught

A note for the maintainer, as input to EX-1 (the character lives in the interface) and EX-2 (two modes, or two looks). Written 2026-12-26 after building the board's two looks, Forge and Aether. These are observations from one page, not decisions.

## What held in both looks

- **The six palette tokens are enough.** Bone at four opacities gave every grey the page needed. No colour had to be added, and the page is not short of hierarchy.
- **One red is a strong rule.** With the eye kept to the next step alone, it is found before anything is read. The moment a second red thing appears, that stops working. The same would be true of the recording indicator in the app.
- **Ember carries "yours".** Used only for what waits on the maintainer and for disagreements, it reads as a second voice, not as decoration. It needs a shape with it (triangle, diamond): ember and bone are close in lightness, so colour alone would not survive a glance.
- **Shape before colour.** Disc, ring, dashed ring, triangle and diamond can still be told apart in the 500px-wide picture, where each is about 10px across. That argues for the app's states having shapes of their own too, as the menu bar eye already does.

## Forge (industrial)

- Condensed type lets a long title sit large in a narrow column. It is the look where density feels natural, and where the map's right-angled lines can be followed with a finger.
- The hatch is the nearest thing to the scratchboard. It was only tried as a ground behind a column, where it works; it was not tried on small elements.
- Stepped motion (five steps in 0.2s) reads as a mechanism and is quick enough not to be in the way. It is the cheaper of the two motions to get right.
- Risk: it is close to the "hairlines, no radius, dense columns" look that many tools share. What makes it Muninn is the hatch and the eye, and little else.

## Aether (futuristic)

- Curved lines show the shape of a chain better when one is lit, and worse when nothing is: unlit, a lane with many lines becomes a tangle.
- Wide light type needs more room than the page has. Titles had to be set a fifth smaller than in Forge to fit the same column.
- The glow is the part that feels alive, and the part most at odds with scratchboard: a scratch is a cut, a glow is a light.
- Eased 0.5s motion is pleasant once and slow the tenth time.

## For EX-2

The two looks changed type, corners, line drawing and motion, and nothing about what the page says or where things are. So "two looks" was cheap: two blocks of CSS variables, about a dozen rules, and a second set of line shapes, over one structure. Two *modes* (simple and advanced) would be a different kind of work, since they change what is shown. This page gives no evidence about modes.

## For EX-1

The page's character came from three custom things: the marks, the eye, and the map. Everything else is plain text and buttons. That suggests a middle path for the app: native controls stay native, and identity goes into a small set of drawn marks and one or two views that are Muninn's own, such as the Ledger's timeline.

## Not learned here

Light mode, Increase Contrast, and how either look sits next to real macOS chrome. The page is dark only and lives in a browser.
