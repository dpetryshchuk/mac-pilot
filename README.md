# Mac Pilot

Tell Claude what you want done on your Mac and watch an arrow do it, in any app.

- **Fast.** It finds buttons, fields and menus by name instead of studying screenshots. A list of a few hundred controls takes about a third of a second.
- **Visible.** Every move is drawn by one arrow that stays above all windows.
- **Works in the background** where the app allows it.
- **T3 Code in the notch:** hover over the notch, type, press Enter, and the reply comes back there. Turn it on with `bin/mac chat FOLDER`.
- **Extra good at Logic Pro:** faders, sends, plugin knobs, takes and recording by name.

It reads apps through macOS accessibility, and uses [Cua Driver](https://cua.ai/docs/cua-driver) to see and drag things that have no name.

## Install

Needs a Mac with Xcode command line tools, and Claude Code. Apps should be in English for menu names to match the examples.

    git clone https://github.com/dpetryshchuk/mac-pilot
    cd mac-pilot
    ./build.sh
    mkdir -p ~/.claude/skills
    ln -s "$PWD/skills/mac" "$PWD/skills/logic-pro" ~/.claude/skills/
    bin/mac doctor

`doctor` says what is missing. The app you run it from needs Accessibility permission. Cua Driver is optional.

## Use

Start Claude Code and say what you want:

- "Put my notes window on the left and make a new note called Groceries."
- "Turn on dark mode in System Settings."
- "In Logic, make the chorus bigger than the verse."

Or type it yourself:

    bin/mac on Calculator , click 7 , click Multiply , click 6 , click Equals , list "Edit field"
    bin/mac on TextEdit , menu "File > New" , type "hello" , place left
    bin/mac help

## Good to know

- It can press anything you can. The skill tells Claude to ask before sending, paying or deleting, but that is an instruction, not a lock.
- Some apps, such as Spotify, show no names. Those need Cua Driver and pictures, which is slower.
- Typing and some clicks bring the app forward, or borrow the real pointer for a moment.
- The arrow is drawn on the main display only.

MIT license. Not affiliated with Apple or Cua.
