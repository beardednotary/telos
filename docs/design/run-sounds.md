# Run sounds

A run can have an ambient sound that plays with the phone locked and fades out
as the squad is due home (`lib/services/run_sound.dart`). Each sound is
`assets/sounds/<id>.m4a`, with `<id>` from `kRunSounds`. A sound only appears
at dispatch once its file is in the bundle.

## Sources

| Id | Source | Licence |
|---|---|---|
| campfire | "Campfire Crackling" by Mikhail (soundsforyou), Pixabay, item 119594 | Pixabay content licence |
| rain | "Gentle Rain for Relaxation" by Eryliaa, Pixabay, item 337279 | Pixabay content licence |

## Preparing a recording

Every sound is cut into a seamless loop and levelled to about -28 LUFS, so
switching sounds never changes the volume. With ffmpeg, for a source of length
D seconds:

1. Trim any fade at either end (the campfire lost 2 s from each end).
2. Cut a 3 s head, the body after it, and the last 3 s.
3. Crossfade the tail into the head (`acrossfade=d=3:c1=qsin:c2=qsin`) and put
   that after the body. The file now ends exactly where it starts, so it
   loops without a seam.
4. Measure with `loudnorm=print_format=summary`, then apply `loudnorm` with
   I=-28, TP=-2, LRA=11 and the measured values (`linear=true`).
5. Encode AAC at 96 kb/s in an `.m4a`.

The campfire is 132 s and 1.6 MB after this (2 s trimmed from each end).

The rain source is 8 min 50 s and steady, so its loop is the 3 minutes from
1:00 to 4:04 with a 4 s crossfade: 180 s and 2.2 MB, at -28.0 LUFS against
the campfire's -28.9.
