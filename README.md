# Logic Pro Producer Agent

A producer for Logic Pro that works the real project. You say "the vocal is too robotic" or
"make the chorus bigger", and an arrow flies to the actual knobs and faders and turns them.

It is a Claude Code plugin around a small, fast command line tool:

- **`logic`**, a Swift tool that finds faders, sends, plugin knobs, tracks and menus by name, moves them, and prints before -> after.
- **[Cua Driver](https://cua.ai/docs/cua-driver)** for what Logic gives no name: pictures of a window, clicks and drags on regions, takes and plugin graphics, and other apps.
- **A producer agent and two skills**, so Claude knows which value to reach for and how to behave in a session.

## Install

Needs a Mac with Xcode command line tools, and Logic Pro with its interface in English.

    git clone https://github.com/dpetryshchuk/logic-pro-producer-agent
    cd logic-pro-producer-agent
    ./build.sh
    bin/logic doctor

`doctor` says what is missing. The app you run it from needs Accessibility permission. Cua Driver is only needed for
`look`, `tap`, `drag` and `cua`; its own guide covers installing it and granting permissions.

To use it in Claude Code, start Claude with the cloned and built folder:

    claude --plugin-dir path/to/logic-pro-producer-agent

## Use

    bin/logic help
    bin/logic status , tracks , show
    bin/logic fader "Lead Vox" by 1 , send "Lead Vox" delay by 2 , set "Lead Vox" Compressor#1 Threshold -13dB
    bin/logic section Chorus 56 72 , goto Chorus
    bin/logic take Chorus
    bin/logic run less-robotic "Lead Vox"
    bin/logic look , drag 612 180 700 180

A lone comma joins steps into one flight. Fourteen mixed steps took about four seconds on the author's Mac.

## How it behaves

- Every change is drawn. The arrow sits above every window and rests under the notch. `pace 0.5` makes it twice as fast.
- Every change to a control prints what it was and what it is, read back from Logic. Menu items, keys, typing, `tap` and `drag` only print that they were sent.
- While a take records, steps that change something wait for it to end. `take` and `stop` are the exceptions.
- Nothing plays out loud unless you ask: `play`, `record`, `take`, or `reduction ... aloud`.
- `undo` needs the name of the step, because the last step may be yours.

## Limits

- Clicks on a track header, and `front`, borrow the real pointer for a moment.
- Snapshots hold faders and sends, not pan or plugin knobs.
- Arming one track can disarm another that uses the same input.
- It cannot hear. It reads levels and gain reduction; your ears decide.
- Work on a copy of a project you care about, and save often.

## Layout

| Folder | What it holds |
|---|---|
| `Sources/logic` | the tool: `Logic` transport, tracks, menus; `Mixer`; `Plugins`; `Takes` levels from recordings; `Sections`; `Cua`; `Hand` and `Overlay` the arrow |
| `agents`, `skills` | the producer, how to drive Logic, and vocal mixing starting points |
| `recipes` | saved batches, one step per line; `$1` is the first word you give `run` |
| `docs/menus.txt` | Logic's menu items with their shortcuts |
| `sections`, `snapshots` | your songs' named bars and saved mixes, kept out of git |

Not affiliated with Apple or Cua. MIT license.
