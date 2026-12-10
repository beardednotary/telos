# Run sounds

A run can have an ambient sound that plays with the phone locked and fades out
as the squad is due home (`lib/services/run_sound.dart`). Each sound is
`assets/sounds/<id>.m4a`, with `<id>` from `kRunSounds`. A sound only appears
at dispatch once its file is in the bundle.

## Sources

| Id | Source | Licence |
|---|---|---|
| campfire | "Campfire Crackling" by Mikhail (soundsforyou), Pixabay, item 119594 | Pixabay content licence |
| rain | "Gentle Rain for Relaxation" by Eryliaa, Pixabay, item 337279 | Pixabay content licence (file not added yet) |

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

The campfire is 132 s and 1.6 MB after this.
