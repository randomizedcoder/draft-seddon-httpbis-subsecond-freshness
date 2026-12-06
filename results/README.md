# Experiment guide

Start with [methods, comparisons and limitations](../docs/measurements.md). Each dated directory retains its original provenance; newer source commits do not identify older dirty builds.

| Experiment | Question | Evidence |
|---|---|---|
| [HLS, 25 November](hls-2026-11-25/README.md) | How do playlist lifetimes affect scripted players? | Historical first nginx run; three repetitions per scenario |
| [HLS, 27 November](hls-2026-11-27/README.md) | Do the observations persist after nginx fixes? | Later rerun; busy host and dirty-build caveats retained |
| [Layers, 27 November](layers-2026-11-27/README.md) | What happens across five caches and with a cache lock? | Single ten-second runs; nginx baseline limitations apply |
| [Traffic Server, 3 December](ats-2026-12-03/README.md) | Do a second server and mixed chains agree? | Two implementations by one author; not independent interpretation |
| [Lifetime variation, 4 December](jitter-2026-12-04/README.md) | Does varying lifetimes spread refreshes? | Exploratory fan-out and cost runs; exact dirty source not captured |

For a new, pinned illustration use the [reference demo](../nix/README.md#reference-demo). It does not replace these historical benchmarks. Its verification command recomputes the comparison from sanitized samples and origin counts; raw logs and generated configurations stay outside this repository.
