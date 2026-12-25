---
name: vocal-mixing
description: Starting points and fixes for vocals in Logic Pro - levels, chain order, compressor settings, sends, verse against chorus, and what to change when a vocal sounds robotic, muddy, harsh, thin, dull, uneven or buried. Use when choosing mix values.
---

Starting points, not rules. Read the real levels first, change one or two things, and let the user judge by ear.

## Recording level
Loud notes should peak between -12 and -6 dB. Above -3 dB, turn the input down. `logic levels TRACK` tells you.

## Chain, top to bottom
1. Pitch Correction, set to the song's key. Natural: Response above 100 ms. Obvious effect: near 0 ms.
2. Channel EQ to clean: low cut near 80 to 100 Hz, a small dip where it sounds boxy, 200 to 400 Hz.
3. Compressor, fast, for peaks: 3 to 5 dB down on loud notes only.
4. DeEsser 2 for sharp S sounds, 5 to 9 kHz.
5. Compressor, slow Opto, to even it out: 2 to 3 dB most of the time.
6. ChromaGlow or other saturation, a little.
7. Channel EQ for tone: a gentle lift above 10 kHz if it is dull.

Set thresholds from the take. For D dB of reduction at ratio R, start at: loud level minus D * R / (R - 1).
Input gain and earlier plugins shift this, so confirm with `reduction`.

## Space
Put reverb, delay and a widener on buses and feed them with sends, so one effect serves many tracks.
- Verse: closer and drier. Lower sends, less width.
- Chorus: bigger. About 1 dB louder, sends 2 to 5 dB higher, more width, doubles panned out.
- The singer hears themselves late: turn heavy plugins off while recording. Low Latency Mode also bypasses Pitch Correction.

## What the user says, what to try
| Says | Try first | Then |
|---|---|---|
| robotic | Pitch Correction Response up 30 to 60 ms | Tolerance up |
| muddy | EQ dip 200 to 400 Hz | lower the reverb send, cut lows on the reverb bus |
| harsh | EQ dip 2.5 to 5 kHz | more de-essing, less saturation |
| thin | low cut down to 70 Hz | small lift 150 to 250 Hz |
| dull | lift above 10 kHz | less de-essing |
| uneven | second compressor threshold down 2 to 3 dB | automate the fader |
| squashed | thresholds up 3 dB | slower attack |
| buried | vocal fader up 1 dB, or the beat down 1 dB | dip the beat 2 to 4 kHz |
| far away | reverb send down 3 dB | longer reverb pre-delay |

Watch the Stereo Out peak: keep it under -1 dB while mixing.
