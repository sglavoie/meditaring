# Design principles

Every element in Meditaring should be able to answer one question: why is it here, and why does
it look, move or sound the way it does? These are the answers the app already gives, written down
so new work gives the same ones. When something breaks a rule, either it changes or the rule
does, here, with the reason.

The practice comes first: eyes-free, noticing is the practice, nothing is taken away, no medical
claims (see the README's **Principles**). Everything below serves those.

## Colour: each colour means one thing

| Colour | Means | Used for |
|---|---|---|
| **Moss** (`Palette.accent`) | What can be pressed, and what you chose | Primary buttons, the slide's track, the length pill, a picked chip, a chosen mood, checkmarks |
| **Gold** (`Palette.now`, `nowPale`) | The sit happening now | The slide's fill as it begins, a return's ripple, the breath light, the ring growing on the summary, today's ring waiting |
| **Ink on paper** (`pickInk` over `pickPaper`) | Something picked to look at | A ring tapped on the tree, an entry picked in the key to the wood |
| **Wood** (`Wood.swatch`) | The record | Rings, practice marks, the shares in the stats |
| **Honey** (`slideKnob`) | The hand on the slide | The slide's knob, only |
| **Night** (`Palette.night`) | A sit | The sit screen, whatever the system appearance |
| **Lamplight** (`Palette.lamplight`) | After dark | A summary that comes up after sunset |

- Decoration is never moss: an illustration's symbol is `.secondary`, a bar of data is wood.
- A ring picked is never gold, so a ring you tapped never reads as a ring just grown.

## Type: four roles

Two typefaces, the same in the app, the widgets, the website and the App Store images: **Literata**,
the serif, and **Atkinson Hyperlegible Next**, the sans. Both are variable fonts bundled in
`Shared/Fonts`, and every font is named through `Shared/Typography.swift`: `Font.serif(_:weight:)`,
`Font.sans(_:weight:)`, `oldStyleFont(_:)` and `sectionTitle()`, all at Dynamic Type's text styles.
Never `.font(.body)` or `.fontDesign(.serif)`: they bring back the system's fonts.

| Role | Set in | Examples |
|---|---|---|
| **Title** | `.serif`, at the title styles, often light | Screen titles, a ring's name on the summary, guide headings, the sit screen's prompt (also in your own words, since they stand in for the app's) |
| **Specimen label** | `oldStyleFont` (serif, old-style figures), a little tracking, secondary | The line under the tree, the key's caption, a guide's numbered steps |
| **Instruction** | `.sans`, footnote or callout, secondary | How a control works, a summary's quiet note |
| **Your own words** | `.serif` italic, in curly quotes | A carved word, your reason to sit (marked "your words") |

The app speaks in the serif; it explains in the sans. Text that names no font is in the sans
(`MeditaringApp` sets it for the whole app). The wood's controls and a form's section headers are
the app speaking, so they are serif. Numbers that sit among words use old-style figures; numbers
in a table or a control use `.monospacedDigit()`. Literata's optical size follows the point size
by itself. The system still draws its own chrome in SF Pro: bar buttons, menus, alerts, segmented
controls and share sheets.

## Motion: four kinds, plus the breath

Defined in `Views/Motion.swift`. Pick the one that says what is happening:

- **`Motion.respond`** (0.2 s, ease out): a touch answered. A press, a ring picked.
- **`Motion.place`** (a spring, 0.35 s, hardly any bounce): something a hand moved into place. The
  length pill, a page dot.
- **`Motion.change`** (0.45 s, ease in-out): what's on screen changing in place. A caption's words,
  a highlight, a page turned by a tap.
- **`Motion.speak`** (0.8 s, ease in-out): a line the app says, coming or going. The line under
  the tree, the words on the sit screen.
- **The breath** (`TreeBreath`): anything at rest that moves on its own moves at the breath of its
  page, as the resting tree does, so the home screen already has the pace the sit will.

Choreographed scenes keep their own named timings beside their views, each with a comment saying
why: night falling over a sit (`SessionView.sunset`, `.nightfall`), the summary's dawn and ring, the
launch ripple, a year told, the slide's physics. A new scene can join them; a single fade can't.
Reduce Motion takes every movement that isn't needed to understand the screen.

## One voice at a time

- **The home screen speaks in one line**, under the tree (`Model/TreeLine.swift`), in a fixed order:
  a group you tapped, a welcome back, a month settling into the heartwood, a hint, the totals.
  Nothing else on the home screen announces anything. What isn't said waits, it isn't lost.
- **The summary shows the ring, its name and its returns**, and at most one thing more
  (`SummaryAside`): what ended the sit or why no ring grew, then a milestone, then how you feel,
  then a quiet note. Everything a person can do there but needn't sits in the **…** beside **Done**.
- **A hint is told once** and never needs dismissing.

## Sound and touch

- Every sound is tuned to C, so nothing the app plays rubs against anything else.
- Struck sounds are followed to silence (10 to 22 s natural decays), never cut off. The one
  exception is Natural breath's count bells: they mark a pace, one every few seconds, so each rings
  about until the next (3.5 to 9 s) and still fades out on its own rather than being cut.
- The sit carries itself: a paced sit hands the breath back before the bell
  (`SessionPlan.breathCue`) rather than asking for it in words afterwards. Say it in sound or
  touch before saying it on screen.
- A tap too faint to feel is left out rather than played as a doubt.

## Writing

- Say what happens, not what to do: "A bell rings when the time is up", not "Wait for the bell".
- A return is never a mistake. Numbers are never a score; returns are "neither better nor worse".
- Nothing is missed: no streaks, no counting days away, no "again", no "yet".
- No exclamation marks. No "Great job". The tree does the praising, by growing.
- Short, plain words, in sentences. Curly quotes and apostrophes, and a middle dot (·) between parts.

## Room for large text

Every screen must work at the largest accessibility text size. In order, as text grows:

1. Things that can be smaller give way first: the tree shrinks, down to `TreePage.smallestTree`.
2. Rows that can't fit fold rather than squeeze: the lengths become one menu (`LengthPicker`).
3. Lines wrap to a set limit, then scale a little (never below 0.7), and say the rest to VoiceOver.

## Before adding something, ask

1. Could sound, touch or the wood say this instead of words?
2. If it's words, is there already a place they belong (the line under the tree, the summary's aside)?
3. Which colour, type role and kind of motion is it? If none fits, is it really needed?
4. Does it still work with eyes closed, on silent, face down, with Reduce Motion and at the largest
   text size?
