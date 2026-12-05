# Traffic Server results, 3 December 2026

Summaries behind [Test 9](../../docs/measurements.md#test-9-a-second-implementation-apache-traffic-server): the layered runs and the simulated HLS players, with a prototype for Apache Traffic Server in place of the nginx one.

| Path | Contents |
|---|---|
| `hls/comparison.csv` | One row per policy, pacing and load combination: the median across repetitions of each metric |
| `hls/<policy>-<rep>-<paced>-<load>/summary.json` | One run: discovery and completion percentiles, buffer, stalls, failed reloads, origin playlist requests per segment, and one sample event |
| `hls/mixed-fine/`, `hls/mixed-second/` | One run each with an unmodified Traffic Server shield |
| `layers/<name>/summary.json` | One layered run: the options, then for each path the response count, staleness in milliseconds and origin requests a second |

- **Policies.** `zero` is `max-age=0`; `second` is `max-age=1`; `fine` is `max-age=0, max-age-ms=200`; `background` adds a 200 ms stale-while-revalidate window; `second-stale` is `max-age=1, stale-while-revalidate=3`.
- **Not published.** Per-event CSVs, access logs, `wrk` output, generated configurations and media.

## Layered runs

Options follow `python3 contrib/subsecond-cache/layers.py --ats PREFIX --nginx NGINX`.

| Directory | Options | Chain, origin side first |
|---|---|---|
| `lan/` | (none) | Five Traffic Server |
| `lan-lock/` | `--lock` | Five Traffic Server |
| `wan/` | `--wan` | Five Traffic Server |
| `wan-lock/` | `--wan --lock` | Five Traffic Server |
| `wan500/` | `--wan --fine-ms 500` | Five Traffic Server |
| `wan500-lock/` | `--wan --fine-ms 500 --lock` | Five Traffic Server |
| `mixed-lan/` | `--chain ats,nginx,ats,nginx,ats` | Alternating |
| `mixed-wan500/` | `--wan --fine-ms 500 --chain ats,nginx,ats,nginx,ats` | Alternating |
| `mixed-wan500-lock/` | `--wan --fine-ms 500 --lock --chain nginx,ats,nginx,ats,nginx` | Alternating |

For Traffic Server, `--lock` sets `proxy.config.http.cache.open_write_fail_action` to 5 with 100 read and write retries, 10 ms apart. For nginx it sets `proxy_cache_lock on`.

## What was run

| Item | Value |
|---|---|
| Traffic Server source | Commit `8ea65cd31e9b47b5a8e06c9a2e4c7e4d988c6754` plus the prototype, built from a working tree before it was committed. The source was then committed as `9c6348394bc2d54a85ba0c12bf04b2a6acf3272a` and `060d003e0cb13fb051e57fbbc52058095a691438` |
| SHA-256 of the working-tree diff, new files included | `ce1eab1b75a0103b0c215d5ea89e0caf25be1ad55ad87d22fe16f8ff356633a4`, taken after the runs. Between the runs and the hash, six outcome counters and their test rows were added |
| Unmodified Traffic Server, for the mixed HLS runs | Commit `8ea65cd31e9b47b5a8e06c9a2e4c7e4d988c6754` |
| nginx caches in the mixed chains | The nginx prototype at `8b595d92c` |
| Origin | nginx from nixpkgs, unmodified |
| Host | x86_64 Linux 7.3.3, 24 threads |
| HLS runs | Started 2026-12-03 15:20 -08:00, 77 minutes, 62 scenarios, exit status 0 |
| Layered runs | 2026-12-03 16:52 to 16:55 -08:00, one ten-second run each |

## Limits

- One host, loopback, twenty scripted players.
- The host was not idle: load average 14 when the HLS runs started and 5 when they ended. It was not sampled in between, or during the layered runs.
- Built from a working tree with uncommitted changes, and the hash was taken after later additions, so it does not identify the measured build exactly.
- The stale windows in Traffic Server come from the `stale_response` plugin. Unmodified, it honours no `stale-while-revalidate` window shorter than three seconds, which is why `second-stale` uses three.
- Every HLS scenario sets `open_write_fail_action` to 5. It is not the Traffic Server default.
