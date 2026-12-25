---
name: logic-pro
description: Drive Logic Pro on this Mac - faders, sends, pan, plugin knobs, takes, recording, transport, menus, mix snapshots, regions - fast, with a visible arrow. Use for any request about the open Logic project, vocals, takes or the mix.
---

Tool: `bin/logic`, in the repo that holds this skill (two folders above it). Missing? Run `build.sh` there. `logic help` lists every command, `logic doctor` checks permissions.

- Start with `logic status , tracks , show`. The user may be recording or mid edit.
- Plan first, then send ONE call with every step joined by a lone comma. Read the printed before -> after.
- Never change Logic in a way that hides the move: the user wants to see the arrow do it.
- Never make sound (`play`, `record`, `take`, `reduction ... aloud`) unless the user agreed to it.
- Never undo to clean up after a test. Reverse the value instead. If undo is asked for, name the step.
- Never test on the live project with anything you cannot reverse by value. Regions, takes, files, renames and saving are the user's.
- Before a mix change bigger than one knob: `logic snapshot NAME`, and tell the user the name.
- Levels of takes come from `levels TRACK`, silent and instant. Prefer it to playing.
- Open no window the user did not ask for, except the plugin window a knob needs. It closes itself.

## Which route
1. A named command: `fader`, `send`, `set`, `goto` and so on.
2. `logic menu "A > B"`, with names from `docs/menus.txt`; or `logic list TEXT` then `logic click NAME`.
3. No name at all (regions, take folders, drawn plugin graphics): Cua Driver. `logic look`, read the picture, then `logic tap X Y` or `logic drag X Y X Y` in its pixels. Look again after: these report that they were sent, not what changed. If nothing changed, add `front`.
4. Another app: the `cua-driver` MCP server.

After each request look for one speedup: a repeated batch becomes a recipe, a slow or missing step becomes a command in `Sources/logic`.

Facts: Low Latency Mode always bypasses Pitch Correction, so its note dots stop. Compressor Threshold shows percent, so write dB (`Threshold -13dB`). An armed light blinks. Mixer slots named "audio plug-in" mean the mixer is scrolled down. Track header buttons ignore background clicks.
