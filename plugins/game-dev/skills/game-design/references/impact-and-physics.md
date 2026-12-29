# Impact and physics

What makes a physical action feel and sound good. Latency of the hand, hit-freeze basics and haptics are
`feel-and-look.md`; effect size, screen shake, flashes and reduced motion are `feedback.md`; music, narrow random
variation and sound priority are `sound-and-music.md`. Sources: `evidence/impact-and-physics.jsonl`.

## Material is mostly decay; size is mostly pitch

- On synthesised struck bars, decay was the stronger cue to material and frequency a weaker, real one: rubber and wood
  were heard for fast decay, glass and steel for slow; glass and wood for high pitch, steel and rubber for low
  (research, Klatzky, Pai & Krotkov 2000, partial). The authors warn they varied decay over a wider
  range than frequency, which may favour it.
- On real plates, listeners told steel/glass from wood/plexiglass perfectly, but within each pair they went by size:
  big read as steel or plastic, small as glass or wood (research, Giordano & McAdams 2006, partial). Don't expect glass
  vs steel, or wood vs plastic, to be heard from timbre alone (inference).
- Give higher modes a faster decay (inference). Modes all decaying at one rate did not sound like a solid object (research, Klatzky
  et al., an informal test).

Rules: set material by ring length, size by pitch: bigger rings lower (inference). Let the picture settle what the ear
can't (inference).

## Build a hit in layers

- Attack (the click that says when), body (weight and material), tail (size and room), often a low sweetener; align the
  attacks, give each layer its own band (practitioner, several production guides, snippet; no study tests this).
- A sound that fires dozens of times wants a shorter tail and less sub (practitioner, production guides, snippet).
- Synthesis: one decay parameter per material is enough to sort material categories (research, Klatzky, partial).
  Whether it passes for a recording depends on material and method (research, mixed, snippet). Unpacking ships over
  14,000 recorded files and reuses generic material sets, the softer surface of a pair deciding the sound (developer).

Rule: synthesise where you need control (pitch, size, endless variants) and record where texture carries it; decide each by ear (inference).

## Repetition

- Narrow random pitch and volume (`sound-and-music.md`); never one file twice running (inference). No sourced safe range in
  semitones or dB was found; tune by ear.
- **Rising pitch turns a streak into a phrase.** Peggle steps up a diatonic scale in the key of the current music
  phrase, counting hits from the start of the turn: 26 notes a scale in Peggle 2, and in Peggle Blast 5 sample files
  for all regular peg notes, with a second instrument layered on the pegs that matter (developer, audio team write-ups;
  the second instrument from a snippet).
- Quantise to a scale whenever hits can overlap, so any pile of them stays consonant (inference).
- Unpacking planned 500 items x 15 surfaces x 10 variants, found 75,000 files unworkable and shared materials
  (developer). Spend variants on the sounds heard most (inference).

## Many at once

- Sounds made of many similar events are heard as a texture, summarised by time-averaged statistics rather than event by
  event (research, McDermott et al. 2011, 2013, snippet). These studies don't say where hits stop being countable.
- Cap voices per sound and steal the oldest or quietest; merge hits landing in the same frame (practitioner, snippet;
  quoted caps of 4 to 16 are examples, not findings).

For many hits at once, play the first few clearly, then one combined layer that scales with the count (inference).

## Motion: weight, springs, hit-stop

- A spring is two numbers. Android's presets: damping ratio 0.2 very bouncy, 0.5 medium (its default), 0.75 low, 1
  none; stiffness 50, 200, 1500 (default), 10000 (guideline). Below 1 overshoots. Start values, not proof of feel:
  soft and bouncy for light things, stiff and nearly critical for heavy (inference).
- **Hit-stop scales with damage and has a cap.** Smash Ultimate: a 15% hit freezes 15 frames, cap 30; Melee: 8 and 20
  (opinion, fan wiki of datamined formulas). At 60 fps that is 250/500 and 133/333 ms (inference). These serve big,
  single blows between fighters.
- Nijman's shooter is reported to use about 20 ms per enemy hit (snippet, secondhand, unchecked). For frequent
  actions keep freezes very short and never queue them (inference).
- Leaving debris behind is one of Nijman's tweaks ("permanence", snippet). Cap live bodies (inference).
- Anticipation, follow-through and squash: no game source with numbers. Keep the player's own wind-up short
  (`feel-and-look.md`).

## Sound and picture together

| Finding | Numbers | Source |
|---|---|---|
| Broadcast lip-sync detectability | audio 45 ms early to 125 ms late | guideline, ITU-R BT.1359-1 (via Wikipedia) |
| Hammer hitting a peg, offset unnoticed | about 75 ms early to 188 ms late | research, snippet |
| Touch button, sound only: simultaneous and good | 20-70 ms after touch | research, Kaaresoja 2016 thesis, abstract |
| Touch button, sight only | 30-85 ms | same |
| Touch button, sight and sound together | visual 95 ms, audio 70 ms | same |

Early sound is noticed far sooner than late sound: nothing in nature is heard before it happens (research). **Budget:
sound within 70 ms of the press, with the picture, never ahead of the visible contact** (inference from the table).

Web Audio:
- Schedule on the audio clock, not from timers: main-thread timers slip by tens of ms. The classic pattern wakes every
  25 ms and schedules 100 ms ahead (practitioner, web.dev "A tale of two clocks"). A tap can't be scheduled ahead: play
  it at once, with `latencyHint` "interactive", buffers already decoded (inference).
- `outputLatency` estimates the device delay, Bluetooth included; Safari only from 18.4 (guideline, web.dev). For events
  the game times itself, delay the visual by it (inference). For a tap, the delay cannot be removed.
- Common Bluetooth codecs break the 70 ms budget: one headset measured 173 ms SBC, 166 aptX, 34 aptX LL, 7 wired; another 241 SBC (opinion,
  RTINGS lab tests, snippet). Make the visual hit work
  alone, and test on real devices (inference).

## What "satisfying" rests on, and what turns it sour

- No controlled study of what makes a game action satisfying was found. "Oddly satisfying" explanations (symmetry,
  repetition, how materials behave) are journalism (opinion). PowerWash's team says "satisfying" is the word they hear
  most, and that results are instant (developer, snippet).
- People who say they experience ASMR showed more misophonia, strong dislike of particular sounds
  (research, McErlean & Banissy, as cited in a later PLOS ONE paper). Wet, chewing or scraping sounds need a mute or an
  alternative (inference).
- **Repetition hurts hands.** Holding takes much more motor ability than pressing; offer a toggle, and a way to simplify
  or skip mashing (guideline, Game Accessibility Guidelines).

Rule: offer hold and toggle, and more than one input (inference).

## Test it

- Eyes shut: can a tester name material and size? Sound off: does the hit still feel heavy? (inference)
- Play the most frequent sound repeatedly, then ask what they would turn down (inference).

## What the evidence cannot say

Safe ranges for pitch or level variation. The material research covers struck objects only.
