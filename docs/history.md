# Streaming and historical context

Dave Seddon · Companion to the [explainer](explainer.md) and the [Internet-Draft](../draft-seddon-httpbis-subsecond-freshness.md)

Where the whole-second unit came from, who has asked for finer resolution, and how hardware and links have changed since 1997.

- **Observed staleness.** We have seen live playlists reach players four or five seconds old.
- **How to measure.** Trace one revision from publication through the shield and edge to the first player reload that discovers it. Record origin requests alongside discovery lag. HLS clients have their own playlist reload schedule. [RFC 8216 §6.3.4](https://www.rfc-editor.org/rfc/rfc8216.html#section-6.3.4)
- **HLS already has fine time.** Playlists express fractional segment durations and can timestamp the first sample to milliseconds. [RFC 8216 §§4.3.2.1](https://www.rfc-editor.org/rfc/rfc8216.html#section-4.3.2.1) and [4.3.2.6](https://www.rfc-editor.org/rfc/rfc8216.html#section-4.3.2.6)
- **HTTP does not.** Date and Last-Modified carry whole seconds, though an origin can use a sub-second modification time to generate an opaque ETag. A fine cache directive would let the origin set a lifetime such as 1.25 seconds independently of the media timeline. [RFC 9110 §§5.6.7](https://www.rfc-editor.org/rfc/rfc9110.html#section-5.6.7) and [8.8.3.1](https://www.rfc-editor.org/rfc/rfc9110.html#section-8.8.3.1)

## History of whole-second resolution

The whole-second unit entered HTTP caching in 1997 and has been carried forward unchanged through every revision. The tables list each specification that defines or reuses it, then the requests for finer resolution that we could find.

### In the HTTP specifications

| Date | Document | What it says about time |
|---|---|---|
| May 1996 | RFC 1945, HTTP/1.0 | Freshness is an absolute Expires date. There is no Age field, no max-age and no delta-seconds rule. Retry-After, in an appendix of extra features, takes a date or "an integer number of seconds". [§10.7](https://www.rfc-editor.org/rfc/rfc1945.html#section-10.7) · [Appendix D.2.8](https://www.rfc-editor.org/rfc/rfc1945.html#appendix-D.2.8) |
| January 1997 | RFC 2068, HTTP/1.1 | Introduces `delta-seconds = 1*DIGIT`, the Age field and max-age. Age is "non-negative decimal integers, representing time in seconds". The 2^31 overflow value and the advice to use at least 31 bits appear here, under Age. [§3.3.2](https://www.rfc-editor.org/rfc/rfc2068.html#section-3.3.2) · [§13.2.3](https://www.rfc-editor.org/rfc/rfc2068.html#section-13.2.3) · [§14.6](https://www.rfc-editor.org/rfc/rfc2068.html#section-14.6) · [§14.9](https://www.rfc-editor.org/rfc/rfc2068.html#section-14.9) |
| February 1997 | RFC 2109, cookies | The first reuse outside caching. `Max-Age=delta-seconds`. [§4.2.2](https://www.rfc-editor.org/rfc/rfc2109.html#section-4.2.2) |
| March 1997 | WG list, Roy Fielding | Restores text omitted from RFC 2068 that defines response max-age as an age "(in seconds)". [Message](https://lists.w3.org/Archives/Public/ietf-http-wg/1997JanMar/0651.html) |
| June 1999 | RFC 2616, HTTP/1.1 | Keeps the rule and the Age text. Adds `s-maxage`, also in delta-seconds. [§3.3.2](https://www.rfc-editor.org/rfc/rfc2616.html#section-3.3.2) · [§14.6](https://www.rfc-editor.org/rfc/rfc2616.html#section-14.6) · [§14.9.3](https://www.rfc-editor.org/rfc/rfc2616.html#section-14.9.3) |
| January 2002 | RFC 3229, delta encoding | The `retain` cache directive takes an optional delta-seconds value. [§10.8.1](https://www.rfc-editor.org/rfc/rfc3229.html#section-10.8.1) |
| May 2010 | RFC 5861 | stale-while-revalidate and stale-if-error import delta-seconds from RFC 2616. [§3](https://www.rfc-editor.org/rfc/rfc5861.html#section-3) · [§4](https://www.rfc-editor.org/rfc/rfc5861.html#section-4) |
| 2011–2012 | RFC 6265, RFC 6797 | Cookie Max-Age and Strict-Transport-Security max-age use the same unit. [RFC 6265 §5.2.2](https://www.rfc-editor.org/rfc/rfc6265.html#section-5.2.2) · [RFC 6797 §6.1.1](https://www.rfc-editor.org/rfc/rfc6797.html#section-6.1.1) |
| June 2014 | RFC 7234, HTTP/1.1 caching | Moves delta-seconds into the caching document. The overflow rule now applies to every delta-seconds value. Retry-After gets its own `delay-seconds` rule in RFC 7231. Prefer `wait` adopts delta-seconds the same month. [RFC 7234 §1.2.1](https://www.rfc-editor.org/rfc/rfc7234.html#section-1.2.1) · [RFC 7231 §7.1.3](https://www.rfc-editor.org/rfc/rfc7231.html#section-7.1.3) · [RFC 7240 §4.3](https://www.rfc-editor.org/rfc/rfc7240.html#section-4.3) |
| April 2016 | RFC 7838, Alt-Svc | The `ma` parameter is delta-seconds. [§3.1](https://www.rfc-editor.org/rfc/rfc7838.html#section-3.1) |
| June 2022 | RFC 9111, HTTP caching | The current definition, unchanged in substance from 1997. [§1.2.2](https://www.rfc-editor.org/rfc/rfc9111.html#section-1.2.2) · [§5.1](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.1) |
| June 2022 | RFC 9211, RFC 9213 | Cache-Status `ttl` is an integer number of seconds. Targeted fields say implementations should not consume a max-age with a decimal value. [RFC 9211 §2.4](https://www.rfc-editor.org/rfc/rfc9211.html#section-2.4) · [RFC 9213 §2.1](https://www.rfc-editor.org/rfc/rfc9213.html#section-2.1) |
| September 2024 | RFC 9651, Structured Fields | The Date type is an integer number of seconds. [§3.3.7](https://www.rfc-editor.org/rfc/rfc9651.html#section-3.3.7) |

### Requests for finer resolution

| Date | Where | What was asked and what happened |
|---|---|---|
| June 2011 | HTTP WG list | Poul-Henning Kamp, the author of Varnish, wrote that "some high volume sites cache content for only a couple of seconds" and that one-second granularity is "a serious limitation on caching policy". He proposed `delta-seconds = 1*DIGIT [ '.' *DIGIT]`. Mark Nottingham replied that such lifetimes had been useful in controlled deployments, that nothing prevented a Cache-Control extension with higher precision, and that Date has one-second resolution. The grammar was left as it was. [Proposal](https://lists.w3.org/Archives/Public/ietf-http-wg/2011AprJun/0474.html) · [Reply](https://lists.w3.org/Archives/Public/ietf-http-wg/2011AprJun/0480.html) |
| July 2012 | nginx mailing list | A user asked for `proxy_cache_valid 200 301 302 500ms`. The reply was that it could not be done, and that millisecond granularity would limit the maximum time to about 24.8 days. That is the 31-bit limit: in milliseconds, 31 bits last under 25 days. [Question](https://mailman.nginx.org/pipermail/nginx/2012-July/034628.html) · [Reply](https://mailman.nginx.org/pipermail/nginx/2012-July/034651.html) |
| February 2017 | Unpublished draft by Dave Seddon | Proposed a centisecond suffix for cache directives, alongside stale-while-revalidate for Expires, for live streaming manifests. It was an initial draft for discussion with potential co-authors and was not published. |
| March 2018 | nginx ticket 1505 | "Milliseconds and dynamic time support for *_cache_valid". `proxy_cache_valid 200 200ms` is rejected as an invalid time value. The ticket remains open. [Ticket](https://trac.nginx.org/nginx/ticket/1505) |
| May 2019 | HTTP WG issue | A request to allow fractional values for Prefer `wait`, because "sub-second values seems necessary for this header to be practically useful". It was closed as out of scope for the documents then in progress. [http-core issue 227](https://github.com/httpwg/http-core/issues/227) |
| February 2020 | Varnish | The parser for max-age and Age began to accept and ignore a decimal point. The source comment reads "to be future compatible with fractional seconds". [Commit](https://github.com/varnishcache/varnish-cache/commit/aaaf7b383339b18f368935ff3fd38a6575c15666) · [Source](https://github.com/varnishcache/varnish-cache/blob/master/bin/varnishd/cache/cache_rfc2616.c) |
| August 2025 | HLS second edition draft | Recommends that successful responses to non-blocking playlist requests be cached for half the Target Duration. Target Duration is a whole number of seconds, so a one-second target calls for a 500 ms lifetime. The recommended target is six seconds; live sport commonly uses two, and some services use one. [Appendix B.1](https://datatracker.ietf.org/doc/html/draft-pantos-hls-rfc8216bis-22#appendix-B.1) |
| November 2026 | Media over QUIC Transport | Defines `MAX_CACHE_DURATION` for relay caches in integer milliseconds. [draft-ietf-moq-transport-23 §10.3](https://datatracker.ietf.org/doc/draft-ietf-moq-transport/) |

- **Search coverage.** We searched the Squid, Apache Traffic Server, HAProxy and Envoy issue trackers and the HTTP WG repositories for terms such as "sub-second" and "milliseconds" with "max-age", and found no similar requests. We did not search mailing lists or the Squid Bugzilla, so earlier discussions may exist. Pointers are welcome.
- **Who asked.** Each request came from someone operating or building a reverse proxy cache.
- **Where each stopped.** The wire format has no place for a fraction, and decimals are unsafe to send to deployed caches.

## Finer resolution in other systems

Other systems that expire or validate cached state began with coarse time and later needed finer time. [Finer time resolution in other systems](precedents.md) describes each, with sources.

| System | Before | After | How it was added |
|---|---|---|---|
| Redis key expiry | Seconds | Milliseconds | New commands beside the old |
| Linux neighbour cache | Seconds and clock ticks | Milliseconds | New `_ms` settings; old ones marked obsolete |
| Kafka log retention | Hours | Minutes and milliseconds | New settings with a stated precedence |
| HLS segment durations | Whole seconds | Decimal seconds | Gated on a declared version |
| File timestamps | Seconds, then clock ticks | Nanoseconds | Extra fields; later a change counter |
| POSIX interfaces | Seconds, then microseconds | Nanoseconds | New functions beside the old |
| syslog timestamps | Seconds | Up to microseconds | A new message format |
| HTTP validators | Last-Modified, one second | ETag, no time unit | A new field beside the old |
| Web timers | Milliseconds | Sub-millisecond | A new interface; later coarsened for security |
| DNS, memcached, CoAP | Seconds | Unchanged | |

- **A new name beside the old one.** Most of these kept the existing value's unit and added a second value. This proposal does the same.
- **Finer time narrows the window; it does not close it.** File systems still needed a change counter, and HTTP still needs ETag.

## Hardware then and now

| Storage example | Read | Write | What the figures measure |
|---|---:|---:|---|
| Seagate Cheetah 4LP, 1997 spinning disk | 10.69 ms | 11.69 ms | Estimated time to reach data on the platter. The manual gives typical average seek plus controller overhead of 7.7 ms for reads and 8.7 ms for writes. Average rotational delay adds 2.99 ms to either. [Seagate product manual, §§4.1–4.2, note 6](https://www.seagate.com/support/disc/manuals/scsi/29120b.pdf) |
| Micron 7450 PRO, data-centre NVMe SSD | 80 µs | 15 µs | Median latency for random 4 KB operations with one request outstanding. [Micron product brief, E1.S specifications and latency footnote](https://www.micron.com/content/dam/micron/global/public/products/product-flyer/7450-nvme-ssd-product-brief.pdf) |

- Cloudflare lists the 7450 PRO in its Gen 12 edge servers alongside a 96-core processor, DDR5-4800 memory and two 25 GbE ports. [Cloudflare’s Gen 12 server specifications](https://blog.cloudflare.com/gen-12-servers/)
- The drive figures illustrate the change in local I/O timescales. A cache hit can also come from RAM, and a revalidation can incur an upstream round trip.
- Today an origin can choose immediate staleness or a full second, even when its caches can serve many requests in between. [RFC 9111 §4.2](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2)

## Sending a live playlist

| Link | Rate | Source |
|---|---:|---|
| Fast Ethernet, 1995 | 100 Mb/s | [IEEE 802.3u-1995](https://standards.ieee.org/ieee/802.3u/1079/) |
| PPP over SONET, 1994 | 155.52 Mb/s | [RFC 1619](https://www.rfc-editor.org/rfc/rfc1619.html) |
| One port of a Cloudflare Gen 13 server, which has two | 100 Gb/s | [Cloudflare Gen 13](https://blog.cloudflare.com/gen13-config/) |

| Published live media playlist | Body size | At 100 Mb/s | At 100 Gb/s |
|---|---:|---:|---:|
| [RFC 8216 §8.2](https://www.rfc-editor.org/rfc/rfc8216.html#section-8.2), three segment URLs | 257 B | 20.6 µs | 20.6 ns |
| [Apple’s low-latency HLS example](https://developer.apple.com/documentation/http-live-streaming/enabling-low-latency-http-live-streaming-hls), including partial segments and rendition reports | 2,466 B | 197 µs | 197 ns |

- **Method.** We counted the uncompressed playlist text with LF line endings, including the final LF, and removed document indentation. For one idle link, serialisation time is `8 × body bytes / link rate in bits per second`.
- **Caveats.** These are example sizes. Window length, URI length and the number of parts affect production playlists. A cache refresh also pays for framing, transport, queueing, propagation and upstream processing.
- **Reading.** Even on the slower link the larger body takes under 0.2 ms to serialise, so a 1,000-fold increase in bandwidth saves about 0.197 ms. A conditional request answered with 304 transfers no playlist body at all. [RFC 9110 §15.4.5](https://www.rfc-editor.org/rfc/rfc9110.html#section-15.4.5)
