# `ttstool` vs `chunktts` benchmark notes

This repository contains a no-chunk reimplementation experiment alongside timing notes
from live runs against the same lecture input.

## Test input

- `ttstool/lecture03_intelligence_tts.txt`
- `chunktts/lecture03_intelligence_tts.txt`

These are separate files in separate repositories. They are similar in purpose, but the
benchmark results below use each tool with its own local input file and its own local
`.env` API key.

## Summary

- `chunktts` was fastest in the successful run that actually used chunking.
- Direct no-chunk `ttstool` output to compressed formats was problematic.
- Direct `opus` output produced a bad file.
- Direct `mp3` output was playable, but not seekable.
- `ttstool` was therefore switched to `wav` as the safer default output format.
- Direct `wav` output worked, but it was much slower than chunked `chunktts`.

## Recorded runtimes

| Tool | Output format | Behavior | Runtime | Notes |
| --- | --- | --- | ---: | --- |
| `chunktts` | `opus` | Success | `32.15s` | Fresh `./src/app` build, chunking active, 41 chunks |
| `ttstool` | `wav` | Success | `74.29s` | Playable output, safer default format |
| `ttstool` | `mp3` | Success with bad UX | `37.35s` | File played, but seeking was bad |
| `ttstool` | `opus` | Bad output | `91.71s` | Output file could not be played correctly |
| `chunktts` | `opus` | Stale-binary run | `71.57s` | Earlier run used `./chunktts`, which was older than source |

## Important caveat about the stale `chunktts` run

One earlier `chunktts` timing was misleading:

- Command used: `./chunktts`
- Result: `real=71.57`
- Problem: that binary was stale and older than the current source tree

The meaningful `chunktts` benchmark is the fresh `./src/app` run:

- `real=32.15`
- `user=7.93`
- `sys=0.50`
- `maxrss=127820`
- `exit=0`

That run also logged:

- `starting TTS pipeline for 41 chunk(s)`

## Exact successful chunked run

```sh
cd /home/ageralis/chunktts && \
  set -a && source .env && set +a && \
  /usr/bin/time -f 'real=%e user=%U sys=%S maxrss=%M exit=%x' \
  ./src/app lecture03_intelligence_tts.txt /tmp/chunktts_lecture03.opus
```

Output:

```text
[info] config file not found at /home/ageralis/chunktts/src/config.json; using built-in defaults
[info] starting TTS pipeline for 41 chunk(s) from lecture03_intelligence_tts.txt, please wait...
real=32.15 user=7.93 sys=0.50 maxrss=127820 exit=0
```

## Exact `ttstool` compressed-format runs

### Direct `wav`

```text
[info] loaded config from /home/ageralis/ttstool/config.json
[info] wrote audio to tmp/ttstool_lecture03.wav
real=74.29 user=0.24 sys=0.27 maxrss=108776 exit=0
```

Result:

- The file was playable.
- This is the current safer default for `ttstool`.
- It was still much slower than the successful chunked `chunktts` run.

### Direct `mp3`

```text
[info] loaded config from /home/ageralis/ttstool/config.json
[info] wrote audio to /tmp/ttstool_lecture03.mp3
real=37.35 user=0.05 sys=0.05 maxrss=35040 exit=0
```

Result:

- The file played.
- Seeking was bad.

### Direct `opus`

```text
[info] config file not found at /home/ageralis/ttstool/src/config.json; using built-in defaults
[info] wrote audio to /tmp/ttstool_lecture03.opus
real=91.71 user=0.03 sys=0.02 maxrss=21684 exit=0
```

Result:

- The file was not usable as a good final output.
- This was part of the reason to stop using direct `opus` output in `ttstool`.

## Current direction for `ttstool`

`ttstool` now defaults to `wav` instead of `opus` or `mp3` because the direct compressed
outputs had output-quality or seekability issues.

At the time of writing this file, the successful runtime values captured in the session are
those listed above. To reproduce the `wav` timing, run:

```sh
cd /home/ageralis/ttstool && \
  set -a && source .env && set +a && \
  /usr/bin/time -f 'real=%e user=%U sys=%S maxrss=%M exit=%x' \
  ./src/app lecture03_intelligence_tts.txt /tmp/ttstool_lecture03.wav
```
