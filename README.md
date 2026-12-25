# Logic Pro Producer Agent

Tell Claude "make the chorus bigger" and watch an arrow do it in your open Logic Pro project.

## Install

Needs a Mac with Xcode command line tools, Claude Code, and Logic Pro in English.

    git clone https://github.com/dpetryshchuk/logic-pro-producer-agent
    cd logic-pro-producer-agent
    ./build.sh
    mkdir -p ~/.claude/skills
    ln -s "$PWD/skills/logic-pro" ~/.claude/skills/logic-pro
    bin/logic doctor

`doctor` says what is missing. The app you run it from needs Accessibility permission.
[Cua Driver](https://cua.ai/docs/cua-driver) is optional: it lets Claude see Logic's windows and drag things that have no name, like regions.

## Use

Open your project, start Claude Code, and say what you want:

- "The vocal is too robotic."
- "Make the chorus bigger than the verse."
- "Take the chorus again from the top."

It moves the real faders and knobs, tells you the old and new values, and plays nothing out loud unless you ask.
It cannot hear, so your ears decide. Save often.

Prefer typing commands? `bin/logic help`.

MIT license. Not affiliated with Apple or Cua.
