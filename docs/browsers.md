# Browsers, engine by engine

Dave Seddon · Companion to the [explainer](explainer.md#browsers) and the [Internet-Draft](../draft-seddon-httpbis-subsecond-freshness.md)

The explainer has the summary across the three engines, the likely objections and the open question. This page has the detail for each engine.

The facts were read from each engine's source tree on 24 November 2026. They are a source read, not a test. Items we could not confirm are marked. The lines behind the survey table, at pinned commits, are quoted in [survey-notes.md](../survey/survey-notes.md).

## Chromium

Covers Chrome. Browsers built on Chromium, such as Edge, share this network stack; we did not check them individually.

**Today**

- Freshness and age are computed in microseconds. Request and response times are stored on disk in microseconds. No expiry is stored; freshness is recomputed from the headers on each use.
- The network cache matches the prefix `max-age=` and accepts digits only. `max-age-ms=200` is ignored. `max-age=0.2` is treated as absent, so the cache falls through to Expires or the heuristic.
- The renderer's memory cache has a second parser that reads the value as a floating-point number, so it uses `max-age=0.2` as 200 ms where the network cache ignores the directive.
- `Age` is parsed as an unsigned integer. `Age-Ms` is never read.

**Local caching and concurrency**

- One request per URL validates or fetches at a time. Others queue behind it, and several can share one network response. A queued request gives up after 20 seconds and goes to the network without the cache.
- The renderer's in-memory cache reuses a resource regardless of headers while the document is loading. Responses to `fetch()` and XHR are not kept there, so they reach the HTTP cache and its freshness rules.
- The back/forward cache keeps whole pages for up to ten minutes, independent of `max-age`. Speculative prefetch keeps responses for 300 seconds by default.
- `stale-while-revalidate` forces a synchronous check 60 seconds after the first stale use.
- Request `Cache-Control` is recognised only as `no-cache` or `max-age=0`. `min-fresh`, `max-stale` and other `max-age` values are ignored.
- `Retry-After` is read for speculative prefetch, captive-portal detection and reliability reporting. We found no handling for navigation or `fetch()`.

**If Chromium changes nothing**

- No impact. A paired response behaves as its base says.
- The request companions and `Retry-After-Ms` do nothing, as their bases do nothing today.

**If Chromium chose to support it**

- Existing arithmetic and storage have sub-second resolution, but opt-in support also needs companion selection, configured-source rules, elapsed-time handling and validation behavior. A parser change alone does not establish conformance.
- Both parsers would need the same rule, or the renderer and network cache would disagree on freshness.
- A fine age needs more. Age is measured with the wall clock, and a backward step extends freshness. The draft's accounting rule is stricter than that.

**Privacy**

- `Cache-Control` is readable by cross-origin script, so `max-age-ms` would be visible. `Age-Ms` is not readable unless the server exposes it.
- Script timers resolve 100 µs, or 5 µs when isolated, with jitter. Both are finer than the new field.

**Assessment.** Existing time types may reduce the storage work, but no implementation-cost estimate is demonstrated. Retaining current behavior applies the base. Expect "little local benefit" and "two parsers" as objections.

Sources: [`http_response_headers.cc`](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/net/http/http_response_headers.cc) · [`http_response_info.cc`](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/net/http/http_response_info.cc) · [`http_cache.h`](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/net/http/http_cache.h) · [`http_cache_util.cc`](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/net/http/http_cache_util.cc) · [`resource_fetcher.cc`](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/third_party/blink/renderer/platform/loader/fetch/resource_fetcher.cc) · [`http_parsers.cc`](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/third_party/blink/renderer/platform/network/http_parsers.cc)

Not confirmed: that the renderer memory cache uses a fraction end to end, which was traced through the parser in the source and not tested; any earlier Chromium discussion of sub-second lifetimes.

## Firefox

**Today**

- All freshness arithmetic is in unsigned 32-bit whole seconds. The current time is the wall clock truncated to seconds. A source comment says the logic "can't have better resolution than seconds".
- `max-age` is read as an integer. Given `max-age=0.2`, the parser takes 0 and stops at the point, so any directives after it in that field are not read. The tokenizer treats `max-age-ms` as one unknown word and ignores it. `Age` is read with `atoi`. `Age-Ms` is never read.
- Because the clock is truncated, a `max-age=1` response is fresh for somewhere between zero and one second of real time. This is our inference from the code, not a test.
- The cache entry's expiry is stored on disk as 32-bit seconds.

**Local caching and concurrency**

- An absent entry has one writer; other requests queue until it finishes. A stale entry gets one conditional request and the others wait.
- A waiting request goes to the network after 20 seconds. A suspended writer is bypassed after 5 seconds. Navigations do not wait for a busy entry.
- The image, stylesheet and script memory caches hold expiry in whole seconds. A stylesheet or script already loaded by the page is reused regardless of expiry.
- `stale-while-revalidate` revalidation is dispatched at idle priority.
- Request `max-age`, `min-fresh` and `max-stale` are honoured.
- The network stack does not act on `Retry-After`. Application code such as Sync reads it. `Prefer` is only sent, as `Prefer: safe`.

**If Firefox changes nothing**

- No impact. A paired response behaves as its base says.
- A sender choosing `max-age=1` as the base gets less than a second of local reuse in Firefox, as today.

**If Firefox chose to support it**

- This is real work: a millisecond deadline in the entry metadata, which is a format change or a new metadata element, and a change to every comparison that uses seconds, including the memory caches.
- A sub-second stale window would often close before an idle-priority revalidation starts. This is our inference.
- The request companions would be meaningful here, because Firefox honours their bases.
- A fine age also needs elapsed-time accounting. Age uses the wall clock; a request time in the future is clamped.

**Privacy**

- Script timers resolve 1 ms by default, 20 µs when isolated, and 16.7 ms or coarser with fingerprinting resistance. At the default, the new field is no finer than the timer.

**Assessment.** Retaining current behavior applies the base. Whole-second storage and comparisons imply broader changes than in the other surveyed engines, but no total cost estimate is demonstrated. The proposal does not depend on Firefox opting in.

Sources: [`nsHttpResponseHead.cpp`](https://searchfox.org/firefox-main/source/netwerk/protocol/http/nsHttpResponseHead.cpp) · [`CacheControlParser.cpp`](https://searchfox.org/firefox-main/source/netwerk/protocol/http/CacheControlParser.cpp) · [`nsHttp.cpp`](https://searchfox.org/firefox-main/source/netwerk/protocol/http/nsHttp.cpp) · [`nsICacheEntry.idl`](https://searchfox.org/firefox-main/source/netwerk/cache2/nsICacheEntry.idl) · [`CacheEntry.cpp`](https://searchfox.org/firefox-main/source/netwerk/cache2/CacheEntry.cpp) · [`SharedSubResourceCache.h`](https://searchfox.org/firefox-main/source/layout/style/SharedSubResourceCache.h) · related test flakiness from whole-second granularity: [bug 1762147](https://bugzilla.mozilla.org/show_bug.cgi?id=1762147)

Not confirmed: back/forward cache rules; whether the cache index keeps its own copy of the expiry.

## Safari and WebKit

Safari's HTTP cache is WebKit's own network cache, which is open source. The system URL cache is switched off for web content. The transport underneath is closed source, and we cannot confirm that shipping Safari matches the public tree.

**Today**

- Freshness and age are computed in floating-point seconds. The disk cache stores its timestamp in floating point, without rounding.
- `max-age`, `max-stale`, `min-fresh` and `stale-while-revalidate` are parsed as floating-point numbers. `max-age=0.2` is accepted as 200 ms, which the HTTP grammar does not allow. A fractional `Age` is accepted too.
- `max-age-ms` matches no branch of the parser and is ignored. `Age-Ms` is never read.
- Age excludes the request delay. The source comment reads "No compensation for latency".

**Local caching and concurrency**

- A subresource that is still loading is shared between requests in the same page. `fetch()` responses are not shared this way.
- Background revalidations are de-duplicated per entry. We found no general coalescing of identical requests in the network cache.
- The back/forward cache keeps pages on its own timer. History navigation may use stale entries.
- `stale-while-revalidate` is on by default. Its tracking bug is currently reopened.
- Request `max-age`, `min-fresh` and `max-stale` are honoured.
- We found no handling of `Retry-After` or `Prefer` in the loader and network code.
- Tracking prevention caps the cache lifetime of some resources at seven days. That is unaffected.

**If WebKit changes nothing**

- No impact. A paired response behaves as its base says.
- WebKit's network cache keeps acting on a fractional `max-age`. Chromium's network cache ignores it and Firefox reads zero, so sites cannot rely on it.

**If WebKit chose to support it**

- Existing arithmetic and storage have sub-second resolution. Opt-in support would also need selection, configured-source rules, consistent age generation and validation behavior; it is not just a parser change.
- A fine age needs more: the request delay that RFC 9111 adds to age, and elapsed-time accounting. Age uses the wall clock only; records dated in the future are discarded, and we found no other guard.
- Without request coalescing, several simultaneous `fetch()` calls for an expired entry may each go to the network. This is the one place we found where a short lifetime could multiply local requests. It is our inference from not finding coalescing, not a test.

**Privacy**

- Script timers resolve 1 ms, or 20 µs when isolated. At the default, the new field is no finer than the timer.

**Assessment.** Retaining current behavior applies the base. Existing fine time types do not establish a low total implementation cost. Expect "we already accept a fraction"; other surveyed implementations do not handle that fraction the same way.

Sources: [`CacheValidation.cpp`](https://github.com/WebKit/WebKit/blob/653d68255fdfb2e61001c00bfe40714b3f23f7a6/Source/WebCore/platform/network/CacheValidation.cpp) · [`NetworkCache.cpp`](https://github.com/WebKit/WebKit/blob/653d68255fdfb2e61001c00bfe40714b3f23f7a6/Source/WebKit/NetworkProcess/cache/NetworkCache.cpp) · [`CachedResourceLoader.cpp`](https://github.com/WebKit/WebKit/blob/653d68255fdfb2e61001c00bfe40714b3f23f7a6/Source/WebCore/loader/cache/CachedResourceLoader.cpp) · [`AsyncRevalidation.cpp`](https://github.com/WebKit/WebKit/blob/653d68255fdfb2e61001c00bfe40714b3f23f7a6/Source/WebKit/NetworkProcess/cache/AsyncRevalidation.cpp) · [`NetworkSessionCocoa.mm`](https://github.com/WebKit/WebKit/blob/653d68255fdfb2e61001c00bfe40714b3f23f7a6/Source/WebKit/NetworkProcess/cocoa/NetworkSessionCocoa.mm) · [stale-while-revalidate bug 201461](https://bugs.webkit.org/show_bug.cgi?id=201461)

Not confirmed: behaviour of shipping Safari; suspend handling; how Safari's native HLS playback caches, which is handled by the system media stack.
