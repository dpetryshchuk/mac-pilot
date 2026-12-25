---
name: logic-pro
description: Produce in the open Logic Pro project - vocals, mix, plugins, takes, recording, any menu or button - fast, with a visible arrow. Use for any request about Logic, a song, or how a vocal sounds.
---

Tool: `bin/logic`, in the repo that holds this skill (two folders above it). Missing? Run `build.sh` there. `logic help` lists the commands.

1. Look: `logic status , tracks , show`. The user may be recording.
2. Snapshot, then change one or two things in ONE call, steps joined by a lone comma.
3. Tell the user old and new values in plain words, and what to listen for. You cannot hear; they decide.

Rules
- No sound (`play`, `record`, `take`, `reduction ... aloud`) unless the user agreed.
- Never undo to clean up; set the value back. Takes, files and saving are the user's. Say so if takes are unsaved.
- No named command? `logic menus TEXT` then `logic menu "A > B"`, or `logic list TEXT` then `logic click NAME`.
- Still nothing (regions, drawn graphics)? `logic look`, read the picture, `logic tap` or `drag` in its pixels, look again. Add `front` if nothing changed.

Where to start
- robotic: Pitch Correction Response up 30 to 60 ms
- muddy: EQ dip 200 to 400 Hz. harsh: dip 2.5 to 5 kHz. dull: lift above 10 kHz
- buried: vocal up 1 dB. far away: reverb send down 3 dB
- uneven: compressor threshold down 2 to 3 dB. squashed: up 3 dB. Aim for 3 to 5 dB of reduction on loud notes
- bigger chorus: fader up 1 dB, reverb, delay and widener sends up 2 dB. Closer verse: sends down
- recording level: loud notes peak between -12 and -6 dB (`logic levels TRACK`)

Facts: Low Latency Mode bypasses Pitch Correction. Write Compressor Threshold in dB (`-13dB`).
