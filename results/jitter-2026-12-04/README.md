# Lifetime variation results, 4 December 2026

Summaries behind [Test 10](../../docs/measurements.md#test-10-varying-the-lifetime-sent): how closely in time ten edge caches validate one response, with and without a sender that varies the lifetime it sends, and what the variation costs the sender.

| Path | Contents |
|---|---|
| `fanout/<upstream>-<edges>-<setting>/summary.json` | One run: the options, then the requests reaching the server the edges talk to, the most in any 10 ms, the number of 10 ms intervals with a request and percentiles of the count in each, and origin requests a second |
| `fanout-after-304/` | The eight shield rows again, after both servers were changed to put the age on a 304 and to keep a stored age across a 304 without one |
| `fanout-validator/` | The same eight rows with `--validator`: the object has an `ETag`, so edges validate against the shield |
| `fanout-before-age-rule/` | The same sixteen runs from a first build, which lowered a lifetime by a share of the whole whatever the age sent |
| `cost/nginx.json`, `cost/traffic-server.json` | Requests a second and 99th-percentile latency for six rounds of each setting, and the load average sampled between rounds |

- **Directory names.** `<upstream>` is what the edges hear: `none` for the origin itself, `nginx` or `ats` for a shield of that kind. `<edges>` is `nginx` or `ats`. `<setting>` is the percentage, `0` for off, with `both` when values are raised as well as lowered.
- **Not published.** Access logs, `wrk` output and generated configurations.

## What was run

Options follow `python3 contrib/subsecond-cache/fanout.py --ats PREFIX --nginx NGINX --nginx-fine NGINX_FINE`.

| Directory | Options |
|---|---|
| `none-nginx-<setting>/` | `--shield none --edge nginx` |
| `none-ats-<setting>/` | `--shield none --edge ats` |
| `nginx-nginx-<setting>/` | `--shield nginx --edge nginx` |
| `ats-ats-<setting>/` | `--shield ats --edge ats` |

`<setting>` adds `--jitter 10`, `--jitter 20` or `--jitter 10 --both`.

| Item | Value |
|---|---|
| nginx source | Commit `8b595d92c2b37daea9c1945fbc81b493297855b6` plus the variation, built from a working tree with uncommitted changes |
| Traffic Server source | Commit `060d003e0cb13fb051e57fbbc52058095a691438` plus the variation and `fanout.py`, built from a working tree with uncommitted changes |
| Origin | The same nginx build. With `--shield none` it is the sender that varies the lifetime |
| Policy | `max-age=0, max-age-ms=500`; for the cost runs `max-age=60, max-age-ms=60000, stale-while-revalidate=60, stale-while-revalidate-ms=60000` |
| Host | x86_64 Linux 7.3.3, 24 threads |
| Fan-out runs | 2026-12-04 08:25 to 08:31 -08:00, one ten-second run each |
| Cost runs | 2026-12-04, ending 08:38 -08:00; 32 connections, ten seconds, six rounds of each setting in turn |
| First build | 2026-12-04 02:29 to 02:38 -08:00 |
| Runs after the 304 change | 2026-12-04 12:48 to 12:55 -08:00, one ten-second run each |

## Limits

- One host, loopback, ten edges, one object, one run of each fan-out row.
- The host was not idle: load average 4 to 14 during the fan-out runs, 7 to 12 during the cost runs, 20 to 55 during the first build's runs, and 10 to 31 during the runs after the 304 change.
- The observation that a 304 without an age let a response be reused for 4.5 s was made by hand with a script that is not published; its summaries are not here.
- Built from working trees with uncommitted changes. No hash of the diffs was taken, so the measured builds are not identified exactly. The changes were committed afterwards on the `cache-fine-jitter` branches, as nginx `ca39731fd` and Traffic Server `e7d81b18c`; the Traffic Server commit also reformats two scripts and the mutant patches.
- Every edge stores its first copy at the same moment and always has a request waiting: the worst case, by construction.
- The cost figures compare settings within one server, not the two servers.
