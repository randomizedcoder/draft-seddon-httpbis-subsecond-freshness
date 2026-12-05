# For authors of streaming formats: HTTP cannot carry the playlist lifetime HLS recommends

Dave Seddon · [One-page summary](one-pager.md) · [Internet-Draft](../draft-seddon-httpbis-subsecond-freshness.md) · [Measurements](measurements.md)

## HLS

[Appendix B.1](https://datatracker.ietf.org/doc/html/draft-pantos-hls-rfc8216bis-22#appendix-B.1) of the HLS second edition says:

> Successful responses to non-blocking Playlist requests should be cached for half the Target Duration.
>
> Origin servers should use Cache-Control headers to communicate the desired cache lifetime.

`Cache-Control` counts whole seconds, so that lifetime cannot always be sent:

| Target Duration | Where it is used | Half | What `Cache-Control` can say |
|---|---|---|---|
| 6 s | The recommended default | 3 s | `max-age=3` |
| 3 s | | 1.5 s | `max-age=1` or `max-age=2` |
| 2 s | Common for live sport | 1 s | `max-age=1` |
| 1 s | Some services, such as horse racing | 500 ms | `max-age=0` or `max-age=1` |

- **Age has the same limit.** The appendix expects caches to set `Age`, which is whole seconds. A response that spent 900 ms in an upstream cache is reported as `Age: 0`, so even the two-second case loses track of its one second across cache tiers.

## The proposal

Millisecond companions, proposed to the HTTP Working Group:

```
Cache-Control: max-age=0, max-age-ms=500
Age: 0
Age-Ms: 175
```

- **Players need no change.** The origin sets the values and caches use them.
- **Older caches** ignore the companions and apply the whole-second value.
- **Portable.** The Appendix B.1 guidance becomes a header value, in place of per-CDN settings.

## Evidence

- Twenty simulated HLS players, one-second segments: a 200 ms lifetime found new segments as fast as `max-age=0`, for a fifth of the origin playlist requests. [Test 8](measurements.md#test-8-simulated-hls-players)
- **Limits.** One machine and scripted players, not real ones.

## What would help

- Is a sub-second playlist lifetime a real need for HLS deployments, with or without blocking reload? A reply on the HTTP Working Group list would carry weight.
- Is anything in the draft wrong about HLS?

## DASH

This is a question, not a claim. Nothing has been measured with DASH, and the DASH-IF documents we read give no cache lifetime for the MPD.

- The [DASH-IF timing model](https://dashif.org/Guidelines-TimingModel/) notes that a live service may signal a short MPD validity, and that "constant MPD refreshes" can then be required while the MPD rarely changes.
- Services publish `MPD@minimumUpdatePeriod=0`, and the [low-latency guidance](https://dashif.org/docs/CR-Low-Latency-Live-r8.pdf) says to use 0 when unsure.
- When clients refresh that often, would a CDN cache lifetime under one second for the MPD be useful? HTTP offers zero or one second today.
