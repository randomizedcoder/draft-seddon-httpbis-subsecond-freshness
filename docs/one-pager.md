# Sub-second caching for HTTP, on the caches you already run

**Today you can tell an HTTP cache "zero seconds" or "one second". This proposal lets you say "200 milliseconds", while other caches apply the whole-second fallback you choose.**

Fine reuse requires a configured supporting path, including failover. Enable the origin-facing tier first, then downstream tiers once every upstream hop maintains fine age.

Dave Seddon · A proposal for the HTTP Working Group · [Internet-Draft](../draft-seddon-httpbis-subsecond-freshness.md) · [Explainer](explainer.md) · [Measurements](measurements.md)

## Live video needs a lifetime HTTP cannot express

- HLS recommends caching a live playlist for [half the Target Duration](https://datatracker.ietf.org/doc/html/draft-pantos-hls-rfc8216bis-22#appendix-B.1).
- The HLS draft recommends a target of six seconds. Live sport commonly uses two seconds, and some services, such as horse racing, use one.
- **One-second target:** half is **500 ms**, and players reload the playlist about once a second.
- HTTP gives you two choices. `max-age=0` allows no fresh reuse, so each request has to be validated upstream. `max-age=1` allows twice the intended time, so viewers fall behind.
- **Two-second target:** half is one second, which HTTP can state. But `Age` is whole seconds too, so a cache cannot tell the next cache how much of that second is already used.
- Stale-while-revalidate has the same limit: its smallest window above zero is one second.
- **Not only video.** A sale price or live score that many clients request at once has the same two choices. Only video is measured.

## What goes on the wire

```
Cache-Control: max-age=0, max-age-ms=200, stale-while-revalidate=0, stale-while-revalidate-ms=200
Age: 0
Age-Ms: 175
```

- A supporting cache has held this response for 175 ms of its 200 ms. The next cache can reuse it until its age reaches 200 ms, then serve the stored copy while it revalidates until 400 ms. Its own fetch and storage time count towards both.
- `Age-Ms` carries the time already spent upstream. Without it, 900 ms in an upstream cache is reported as `Age: 0`.

## Viewers get new segments as fast as with no caching, for a fifth of the origin requests

Twenty simulated HLS players, an nginx prototype, one-second segments:

| Playlist policy | Extra load | New segment found (95th percentile) | Origin playlist requests per segment |
|---|---|---|---|
| `max-age=0` | No | 967 ms | 20 |
| `max-age=0, max-age-ms=200` | No | 968 ms | **4** |
| `max-age=0, max-age-ms=200` | Yes | 936 ms | 45 |
| The same, plus `stale-while-revalidate-ms=200` | Yes | 971 ms | **5** |

*Median of three runs; a rerun gave 42 and 5 for the last two rows. One busy machine, simulated players, a load generator, no real network. [Test 8](measurements.md#test-8-simulated-hls-players) has every run.*

## Nothing breaks on older caches

| Cache | What it does |
|---|---|
| Implements this, on a path you configured | Uses the millisecond values |
| Older cache, or any path you have not configured | Ignores the companions and applies the whole-second values, as today |
| An intermediary strips the companions | The whole-second values stay in force |

- **You choose the fallback in every response.** Keep `max-age=1, stale-while-revalidate=1` as the bases and every other cache behaves exactly as it does now.
- **No flag day.** Browsers and players need no change. Enable tiers from the origin outward as their complete upstream paths become supporting.

## What it asks of you

- **Configure the whole path.** A cache relies on `Age-Ms` only from upstream caches you have named, including the ones used after a failover.
- **Decide who sees fine timing.** `Age-Ms` is not sent by default.

## Why this matters for HTTP

- HTTP's whole-second unit dates from **January 1997**. One host in our tests answered 25,000 to 44,000 requests from cache in a single second.
- QUIC and Media over QUIC Transport state these times in milliseconds.
- This change gives the HTTP caches and CDNs already deployed the same resolution, with no new protocol and no change for clients.
- Chromium, WebKit, Varnish and Souin, four of the eleven caches and browser engines we read, already compare age at sub-second resolution. The limit is in the wire format, not in every implementation.

## What is still open

- A cache cannot detect that its configured path is wrong.
- The draft adds ten names; one general mechanism was considered.
- A shorter lifetime means more origin requests. That is your choice to make, and it is unmeasured at scale.

## Try it, and tell us where you need it

- **Run it:** `nix run .#demo` in the [nginx prototype](https://github.com/randomizedcoder/nginx/tree/http-cache-millisecond-freshness/contrib/subsecond-cache) · [tests](https://github.com/randomizedcoder/nginx-tests/tree/http-cache-millisecond-freshness)
- **Read it:** [the draft](../draft-seddon-httpbis-subsecond-freshness.md) · [the explainer](explainer.md) · [how eleven implementations behave today](../survey/survey-notes.md)
- **Tell us:** where do your caches, or caches from different vendors, need a lifetime under a second? Open an issue, or reply on the HTTP Working Group list.
