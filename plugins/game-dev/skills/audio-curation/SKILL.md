---
name: audio-curation
description: "Choose, cut, level and place sound effects, ambience and music for an app or game when you cannot hear them. Use when picking SFX or music from packs or freesound, assigning tracks to scenes, building a listening page for a human to judge, or when a human says sounds are \"off\", on the wrong action, \"too long\" or \"sound like glass\". NOT synthesising tones or mastering music."
---

# Curating audio you cannot hear

You are deaf to the files. Everything here exists because picks made by proxy (filename, a feature
vector, a model's caption) were confidently wrong in front of the one person who could hear them.
**The human's ears are the only ground truth; your job is to put few, well-justified, comparable
candidates in front of them.** Record your own GPU and captioning-tool recipes in `~/.claude/local/audio-curation/instance.md`.

## 1. Select by what the source page says, then measure to confirm

- **A filename is what the author called a sound, not what it sounds like.** Picks made by filename
  failed the listening pass, several matched to the wrong action. Read the freesound page: description, tags, comments, rating. Prefer
  pages that state material, number of hits, mic distance and processing.
- **It is foley: the sound must read as the thing beside the picture, not be the thing** (film gravel
  is crocs on pop-rocks). Judge CHARACTER (attack, dull or ringing, number of events, length,
  texture), never source. A chocolate or celery snap can be a twig breaking; a mug set down on wood can be
  a door knock. Rejecting a candidate for its source is the wrong axis.
- **Then measure:** onset count (one hit or six?), spectral centroid (glass reads ~3,600–4,200 Hz,
  wood ~600–1,300 Hz), length. Measurement confirms the description; it never replaces it.
- **Cutting the "strongest onset" from a long take picks the loudest event, which in a paper-rustle
  recording is often a desk bump.** Check the cut's character, not just its length; ignore onsets
  within ~60 ms of each other or the cut truncates to 20 ms.

## 2. Audio-captioning models are a coarse screen, not an ear

Measured against clips a human had already judged:

- Good at **category**: applause, a chant, glass, a cow, footsteps. Use it to reject the wrong kind of
  sound before a human hears it.
- Bad at **pitch direction** (heard a falling scale as "one note"), **counts** (invents "ten
  events"), and synthetic UI sounds (a laser as "a rod striking").
- **A leading prompt poisons it**: listing materials made every caption "a hard object striking…".
  Ask neutrally; validate every new prompt on clips with known human verdicts first (`model-golf` has
  the method for grading a grader).
- Model choice mattered more than prompt: Qwen2-Audio-7B-Instruct beat Audio Flamingo 3 (HF port),
  which heard a chant as a whistle. Re-check before assuming either still holds.
- Music mood and energy ("calm night", "busy market") are category-like, so a captioner is a fair
  check on titles; pair it with measured tempo, onset rate and dynamics.
- **A near miss is a hearing limit, not a prompt problem.** Two freesound fire recordings ("Crackling
  Flames", "Fire Bushes") were heard as heavy rain 3/3 by Gemini 3.1 Pro under every question format, and wind in
  pines drifts to "water". Agreement across runs on a wrong answer looks like confidence; put such clips in front
  of the ear as probes.
- **For a second, targeted pass, yes/no is the safe default; multiple choice is only as good as its foils.**
  Yes/no "is this X?" false-accepted 4/72 far decoys and 6/78 near ones. Multiple choice false-accepted 25/72 and
  14/78, and moving the "none" option into the shuffle with a "match, not closest" question did not help (27/72,
  17/78). Most of those came from one option list, whose vague noise foils ("vinyl record static", "food frying")
  partly match jingles, UI blips and silence. Foils must be specific sounds, never textures. One newer Gemini model is the
  only listener that heard a silent control as silence.
- **CLAP (laion/clap-htsat-unfused, local, free) is a usable category screen and ranker for beds**: 19/23 on the
  labelled clips against Gemini's 20, but a catch-all phrase ("a sound") in the label set dropped it to 13/23, so
  validate every phrase set on labelled clips. It finds the right neighbourhood for fire and wind; for sub-0.4 s UI
  sounds it ranked silence and stingers first. Several windows of one recording crowd its top ranks: keep one per
  recording.
- **Audiobox Aesthetics production quality (PQ) does not detect "no content"**: digital silence scored above the
  labelled clips' mean. A flag at most, never a gate.

### Does this sound fit this scene?

A model that takes audio and images together can judge this from screenshots or a passage of text. Tested on real pairs
(gameplay, video, audio drama) against swapped audio:

- **Ask it to compare, never to rate.** "Which of A and B belongs here?" was right about 8 times in 10 even when the wrong
  clip came from the same game. A 0–10 score for one clip gave the real audio a low mark about half the time, so a low
  score is no evidence of a misfit.
- **Ask every comparison in both orders** and count it only if the same clip wins twice; a split is "can't tell".
- **It knows what belongs, not what is liked.** Between tunes already shortlisted for one brief, it agreed with the
  listener's keep/reject no better than chance could explain. Use it to drop wrong scenes and wrong energy; the last few
  candidates go to the ear.
- Give the scene, not a mood label: two screenshots, or the passage before and after. When two briefs overlap, nearly
  everything gets sorted into one of them.
- A model made to answer in one word can fail while hearing perfectly well: have it describe the clip first.
- **"Which belongs?" is for ambience, music and whole scenes. For a short effect, ask blind instead** ("what is this the
  sound of?", told nothing, played at full level with silence round it) and compare the answer with the request yourself.
  In A/B, plainly wrong effects beat the right ones, and the reasons recited the request back. Asked blind, the wrong ones
  were named for what they are. A clip played at its own quiet level was misheard.
- **Plant two or three plainly wrong clips in every ranking.** If one places well, throw the ranking away.
- A click under about 0.1 s is beyond it: straight to the ear.

### Making a layered sound, ambience or cue

Gather 10 to 25 clips across the likely parts first (attack, body, tail; or air, centre, detail, music). Have the model
hear them and write recipes: which clip, when, how loud, pitch, cut. Render every recipe at one loudness, since louder
wins, then screen the results as above: blind for effects, "which belongs?" for beds and music. Add mixes of your own and
the sound in use now, and shortlist three to six for the person. Always include one unlayered version.

**What to put in the brief.** One line and a picture already gives sensible layers. In one small test, what improved the
result was facts a picture can't show; more frames showed no gain. Give:

1. **The event and what follows from it:** what is touched, breaks or opens, and what it sets off.
2. **What it is made of and how big**, against something else in the scene ("smaller than the door, so higher and quieter").
3. **How often, how close together, and over what.** This sets the length: told that a sound repeats in quick succession,
   the model cut its mixes much shorter. If a tail matters, say so, or it is cut too.
4. **How it should feel, and the world:** two or three plain phrases from the project's own sound notes.
5. **What it must not be:** "not a chime or anything electronic". Without this it drifts to a magic sparkle.
6. **Pictures:** one of the whole screen and one close up; a few frames in order only when the motion is the point.

**Try the plain sound first**, and layer when it lacks something you can name: by ear, one plain sound fit as well as the
layered ones. A blind description that sounds wrong is a reason to look again, not to drop the clip; sounds that fit have
been misnamed. For a bed, offer a version with one faint, far-off living detail. Ask for the best and the worst of each
group as well as "fits", or a good set comes back with no order.

For ambience and music add the place, the time, what comes first and what the centre is, how long it plays,
and what else has the player's attention. Name no layers unless you mean them: it will build whatever you list. Hide the clips'
titles, or it may pick by name.

Keep one catalogue across projects (say, in `~/.claude/local/audio-curation/`), search it before sourcing anything new, and append every by-ear verdict to it.

## 3. Rules that came from a human wincing

- **Celebratory sounds never fall in pitch.** A falling interval reads as failure, a lost life.
  Filter by **measured pitch slope**, not a rise/fall summary (two jingles both summarised "level"
  sloped +5.2 and −5.7). Falling is allowed only where falling means something neutral (closing).
- **A synthesised instrument out of tune is worse than none** (a detuned pluck was the one sound a listener found painful): check the pitch of
  every generated note against its target; Karplus-Strong plucks run sharp.
- **Length budget, each sound bounded by its animation:** UI under 0.3 s, a tap ~0.5 s, level-up
  ~1.5 s, ceremonies ~3 s. A sound that outlasts its animation by seconds gets cut.
- **Sci-fi UI packs sound like lasers in a fantasy world.** Exclude by pack, not by file.
- **One file per candidate.** Several sounds stitched together, or a 6-second clip of many clinks,
  cannot be judged as the one sound it would be in use.
- **Versions of one mix must differ in what they are made of, not in levels.** Versions that share most of their
  layers, a dB or two apart, sound the same to a listener. Before showing them, measure them against each other,
  not only against the last round.

## 4. Level before anyone compares, with a measurement that can fail

- An unlevelled preview set spanned 43 dB; quiet clips "sounded like silence" and others shouted.
  Level every candidate to a common loudness before a human listens (background ambience about
  −28 LUFS, music loops −20, stingers −18).
- **ffmpeg's `ebur128` filter printed `I: 0.0 LUFS` on every file while failing** ("Error
  reinitializing filters" further down the log), and a script applied −20 dB to everything. Measure
  with `loudnorm=print_format=json` (`input_i`, `input_tp`), reject values outside −70…0, and print the
  before and after per file so a column of identical numbers is visible.
- Level loops with a **plain gain**, never compression or `loudnorm` re-encoding, or the loop seam
  breaks; cap the gain so true peak stays under −1 dBTP.
- Slugging titles into one folder collides (a loop and a stinger both named "Victory"); keep kinds in
  separate folders and assert the output count equals the input count.

## 5. Put it in front of the human well

- A listening-room page: sections by job, 2–3 candidates per job (three to six for layered sounds), each labelled with its source and,
  where available, what the captioner heard, so the human can calibrate the machine too.
- **To judge timing or layers, build the scene, not a list of clips:** the real scene, advanced at the
  human's own pace, with the same track in every version, and what each version did shown only after all are heard.
  Offer more than one track, so that a disliked tune doesn't decide it. In the next round change only what they
  named. How to place a cue: `game-design`'s `references/sound-and-music.md`, "Scoring it". Before sending, record
  the page's output and check
  that a faint layer can be heard over the bed.
- Ask about what they hear, record their words verbatim beside the rule it produced (the project's
  audio doc), and re-run selection for the jobs they reject, never just swap in the next-ranked file.
- Licences: read them word for word (CC0, CC BY attribution text, paid-pack "no redistribution");
  a paid asset never goes in a public image. Sprites and other art assets follow the same
  pick-don't-make and no-public-image rules. Render the listening-room page and look at it before
  sending it (`headless-render`).
