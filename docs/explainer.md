# Finer resolution for HTTP durations

Dave Seddon · Discussion proposal for the HTTP Working Group · [Internet-Draft source](../draft-seddon-httpbis-subsecond-freshness.md)

This page gives the reasons for the design: what it is for, how it rolls out, what can go wrong and what it asks of browsers. The rules themselves are in the draft.

| If you want | Read |
|---|---|
| The case in two minutes | [one-pager.md](one-pager.md) |
| The wire rules and registrations | [The Internet-Draft](../draft-seddon-httpbis-subsecond-freshness.md) |
| Test methods and results | [measurements.md](measurements.md) |
| The source lines behind the survey | [survey-notes.md](../survey/survey-notes.md) |
| Each browser engine in detail | [browsers.md](browsers.md) |
| Both prototypes and their conformance gaps | [prototype.md](prototype.md) |
| History, and earlier requests for finer resolution | [history.md](history.md) |
| Other systems that moved to finer time | [precedents.md](precedents.md) |

## Summary

- **Problem.** HTTP expresses freshness and age in whole seconds, through one grammar rule, `delta-seconds`, set by RFC 2068 in January 1997 and unchanged in RFC 9111. An origin can choose immediate staleness or a full second, with nothing between, and a cache cannot report a fraction of a second of age to the next cache. Live streaming is the measured case. A price in a sale, a market quotation and a live score are examples only.
- **Proposal.** Millisecond companions for the cache directives that carry a duration and for the Age field, each sent beside a whole-second fallback that the sender chooses. A cache uses fine values only on a path configured to keep fine age. Everywhere else, and whenever fine metadata is lost, the fallback applies, which can allow longer reuse. Browsers need no change. Retry-After and Prefer `wait` get companions too. [Appendix A](#appendix-a-other-time-related-fields) lists every field.
- **Evidence.** The limit is in the wire format, not in every implementation. Of eleven browser engines and caches we read, four already compare age with the lifetime at sub-second resolution, and none can be told a sub-second lifetime in a standard way. `max-age=0.2` has four different outcomes among them. [Survey](#what-implementations-do-today) In an nginx prototype, twenty simulated HLS players found a new segment within 968 ms at the 95th percentile with a 200 ms lifetime, against 2241 ms with `max-age=1`. These are observations of one implementation on one host. [Measurements](measurements.md)

HTTP already carries upstream age across cache tiers. A new lifetime at each tier is not its intended behaviour. The proposal adds a sub-second lifetime and preserves fractional age on a configured path; it does not repair arbitrary Age handling or guarantee the age of the underlying application data. [RFC 9111 §4.2.3](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2.3)

## Sharing a freshness lifetime

Our live HLS playlists change every second or two. Suppose the origin chooses a 200 ms freshness lifetime. A shield serving the playlist at age 175 ms can report only `Age: 0` in whole seconds. We propose that it send these fields together.

```http
Cache-Control: max-age=0, max-age-ms=200
Age: 0
Age-Ms: 175
```

In production we would expect a stale-while-revalidate window as well, since it lets a cache keep answering while it refreshes. Its smallest value above zero is also one second today, so it gets a companion too:

```http
Cache-Control: max-age=0, max-age-ms=200, stale-while-revalidate=0, stale-while-revalidate-ms=200
Age: 0
Age-Ms: 175
```

- **Stale window.** After the 200 ms of freshness, a supporting cache can serve the stored playlist for another 200 ms while it revalidates. In our tests under load this cut origin requests from 45 per segment to 5; the 95th-percentile discovery time was 936 ms without the window and 971 ms with it. A rerun gave 42 and 5, at 888 and 982 ms. [Test 8](measurements.md#test-8-simulated-hls-players)
- **Keeping today's policy as the fallback.** An operator sending `max-age=1, stale-while-revalidate=1` today can keep those as the bases and add the two companions. Older caches then behave as they do now.
- **Known supporting path.** The edge counts 175 ms upstream, 15 ms for its request and 10 ms in its own cache. At exactly 200 ms the playlist is stale. [RFC 9111 §4.2.3](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2.3)
- **Older cache.** It ignores the companions and applies `max-age=0`. The origin can choose `max-age=1` if a full second is acceptable at older caches.
- **Unknown path.** With that one-second fallback, an older intermediary could hold the response for another 300 ms and still forward `Age: 0` and the original `Age-Ms: 175`. An upgraded edge uses the whole-second policy and drops the unreliable fine age. [RFC 9110 §5.1](https://www.rfc-editor.org/rfc/rfc9110.html#section-5.1)

### Deployment example — streaming the U.S. Super Bowl

- **Scale.** Consider an event serving 30–40 million viewers, with hundreds of millions of HTTP requests per second across all object types. These are workload estimates. For a published comparison, Tubi reported a peak of 15.5 million concurrent streaming viewers during Super Bowl LIX. [Tubi’s event report](https://corporate.tubitv.com/press/4545/)
- **Why the manifest matters.** Caches serve many players from one playlist refresh. A player that reloads just before the cache refreshes can receive a playlist that omits an already available segment. It may then wait another reload interval to discover it. [RFC 8216 §6.3.4](https://www.rfc-editor.org/rfc/rfc8216.html#section-6.3.4)
- **What it buys.** A player that discovers a segment 500 ms earlier has 500 ms more to download it before the same playback deadline. We have not measured how often real players gain that much, or how often it prevents a stall.
- **First result.** Twenty simulated players through two nginx caches found a new segment within 968 ms at the 95th percentile under `max-age=0, max-age-ms=200`, and within 2241 ms under `max-age=1`. `max-age=0` matched the 200 ms figure, with five times the origin requests. [Test 8](measurements.md#test-8-simulated-hls-players)

### Relationship to Media over QUIC

- **MoQ counts cache time in milliseconds.** Its transport draft treats relays as caches. `MAX_CACHE_DURATION` is the number of milliseconds an object can be served from a cache, and the delivery timeouts use the same unit. [draft-ietf-moq-transport-23 §§5.2, 10.3](https://datatracker.ietf.org/doc/draft-ietf-moq-transport/)
- **HTTP remains the deployed base.** Large live events run on HLS and DASH over HTTP caches, and those services will run alongside MoQ for years.
- **What we expect.** Millisecond freshness would let those services use their existing caches closer to the timescales MoQ is designed for. We have yet to measure how far it narrows the gap.

## What implementations do today

We read the source of three browser engines and eight caches in November 2026 to see where the whole-second limit actually lives. The question for each: at what resolution does it measure the age of a stored response, and at what resolution can it be told a lifetime?

| Implementation | Age measured in | Age compared with the lifetime in | `Age` it sends | Given `max-age=0.2` |
|---|---|---|---|---|
| Chromium | Microseconds | Microseconds | None found | Network cache ignores the directive; the renderer's memory cache uses 200 ms |
| WebKit (Safari) | Floating-point seconds | Floating-point seconds | None found | Uses 200 ms |
| Varnish Cache | Floating-point seconds | Floating-point seconds | Whole seconds, rounded down | Reads 0 |
| Souin (Caddy cache) | Nanoseconds | Nanoseconds, against a stored expiry time | Whole seconds, rounded up | Rejects the whole field and does not store the response |
| Apache httpd `mod_cache` | Microseconds | Whole seconds: the age is divided down first | Whole seconds, rounded down | Ignores the directive |
| Envoy cache filters | System clock resolution | Whole seconds: the age is cast down first | Whole seconds, rounded down | Ignores the directive |
| Firefox | Whole seconds | Whole seconds | None found | Reads 0 and drops the rest of the field |
| nginx | Whole seconds | Whole seconds | None | Does not cache the response |
| Squid | Whole seconds | Whole seconds | Whole seconds | Reads 0 |
| Apache Traffic Server | Whole seconds | Whole seconds | Whole seconds | Ignores the directive |
| HAProxy cache | Whole seconds | Whole seconds | Whole seconds | Reads 0, then does not store the response |

Notes on the table:

- **"Compared in microseconds"** means a `max-age=1` response becomes stale one second after it was received, not at the next tick of a seconds counter. The lifetime itself still comes from a whole-second field.
- **Chromium has two caches.** The network cache and the renderer's memory cache both use microseconds, but parse `max-age` differently.
- **Varnish.** The operator can set a sub-second lifetime in VCL. The GitHub repository now points to a successor, Vinyl Cache; the lines cited are the same in both.
- **Souin.** The current time is taken from the request's `Date` field when it has one, which is whole seconds.
- **Apache httpd.** The lifetime is a whole number and the test is "age less than lifetime", so dividing the age down changes no outcome for `max-age`. It could not represent a sub-second lifetime.
- **Envoy.** Both the `cache` and `cache_v2` filters. A response is stale once the age cast to seconds exceeds the lifetime, so it can be reused for up to a second longer.
- **WebKit.** WebKit's own cache code only. The platform network libraries it runs on were not read.
- **"None found"** means no code generating `Age` in the directories read.

What the survey shows:

- **Four of eleven already compare age with the lifetime at sub-second resolution**: Chromium, WebKit, Varnish and Souin. In those, the wire format is the coarsest part. Two more, Apache httpd and Envoy, measure age more finely and reduce it to seconds before comparing.
- **Five are whole seconds throughout.** For them the proposal is new work, not catching up. Firefox, nginx, Squid, Traffic Server and HAProxy are in this group. Firefox's source says so: "The input information for age and freshness calculation are in seconds. Hence, the internal logic can't have better resolution than seconds too."
- **No implementation can be told a sub-second lifetime by an origin in a standard way.** Operators who want one today use private configuration. Varnish documents millisecond durations in VCL, and Fastly documents a duration type with an `ms` suffix. Cloudflare and CloudFront document a minimum of one second.
- **Those that emit `Age` use whole seconds**, including Varnish, which knows the fraction and discards it. nginx emits none and does not read one. The proposal carries fractional age between participating tiers; it is not a general repair for missing Age handling.
- **A fractional `max-age` has four different outcomes** across these implementations: used, read as zero, directive ignored, or response not stored. Chromium's two caches give two of them. Varnish's parser accepts the point on purpose, with the comment "We accept '.' to be future compatible with fractional seconds", and discards the fraction. That is the evidence for a separate companion with a valid base, and against decimal seconds.

So the accurate statement is narrower than "implementations are already sub-second". Some widely used ones are, most are not, and none of them can agree on a sub-second lifetime because HTTP has no way to express one.

Limits of the survey:

- **Read, not run.** It is a source read of one revision of each project on 27 November 2026, not an interoperability or shipping-product test. Outcomes for `max-age=0.2` were traced through each parser by hand.
- **Not read.** HTTP/2 and HTTP/3 timestamps in Chromium, memory caches in Firefox other than the style sheet cache, storage back ends in Envoy and Souin, and how each cache treats a response once its `max-age` has been ignored.
- **Not confirmed.** Whether Fastly's cache honours a sub-second lifetime. The CDN figures come from public documentation only.

The commit read for each project, and the lines each entry rests on, are quoted in [survey-notes.md](../survey/survey-notes.md). Each file read and its SHA-256 are in [survey-sources.csv](../survey/survey-sources.csv). [Browsers](#browsers) has more on the three engines.

## Proposed wire format

| Existing | Proposed companion | What it controls |
|---|---|---|
| `max-age=1` | `max-age-ms=1250` | 1.25 s of freshness since generation or validation |
| `s-maxage=0` | `s-maxage-ms=200` | 200 ms for a shared cache, with the usual shared-cache revalidation requirement |
| `stale-while-revalidate=0` | `stale-while-revalidate-ms=200` | An additional 200 ms from expiry when serving stale is permitted |
| `Age: 1` | `Age-Ms: 1075` | Total estimated age of 1.075 s at this hop |

These four share a freshness lifetime between caches. The rest complete the set.

| Existing | Proposed companion | Where | What it controls |
|---|---|---|---|
| `stale-if-error=1` | `stale-if-error-ms=1500` | Response or request | 1.5 s from expiry in which a stale response can be used after an error |
| `max-age=1` | `max-age-ms=500` | Request | The client prefers a response no older than 500 ms |
| `min-fresh=0` | `min-fresh-ms=500` | Request | The client prefers a response that stays fresh for another 500 ms |
| `max-stale=0` | `max-stale-ms=250` | Request | The client accepts a response up to 250 ms past expiry |
| `ttl=0` | `ttl-ms=25` | Cache-Status parameter | Diagnostic. 25 ms of freshness remained at this cache |
| `Retry-After: 1` | `Retry-After-Ms: 250` | Response field | Retry after 250 ms. Older clients wait one second |
| `wait=1` | `wait-ms=250` | Prefer request field | The client expects processing to take at most 250 ms |

- The directives appear in Cache-Control. The response directives can also appear in a targeted field such as CDN-Cache-Control.
- Retry-After and Prefer `wait` are not caching. The draft keeps them in a separate section that the WG can split out.
- Each companion carries the complete value in unsigned decimal digits. The same spelling works as an Integer in a targeted dictionary. [RFC 9213 §2.1](https://www.rfc-editor.org/rfc/rfc9213.html#section-2.1) · [RFC 9651 §3.3.1](https://www.rfc-editor.org/rfc/rfc9651.html#section-3.3.1)
- The smallest positive value is 1 ms. Appendix C considers other encodings, including an explicit unit for finer resolution.
- The names are provisional. [prototype.md](prototype.md) has notes from a prototype.

### Delta milliseconds

Every whole-second duration in HTTP caching comes from one grammar rule, `delta-seconds = 1*DIGIT`. We propose a sibling rule. The draft's Delta Milliseconds section has the rules; these are the reasons. [RFC 9111 §1.2.2](https://www.rfc-editor.org/rfc/rfc9111.html#section-1.2.2)

```abnf
delta-milliseconds = 1*15DIGIT
```

- **A complete value.** The companion gives the complete duration, not a fraction to add to the base. A cache uses it only when a valid base is present in the same policy field and the cache has a fine age; otherwise the ordinary rules apply.
- **Why fifteen digits.** It is the Structured Fields Integer limit, so the same value parses in Cache-Control and in a targeted dictionary. [RFC 9651 §3.3.1](https://www.rfc-editor.org/rfc/rfc9651.html#section-3.3.1)
- **Why milliseconds.** Fifteen digits of milliseconds cover about 31,700 years. Fifteen digits of microseconds cover under 32 years, and of nanoseconds under 12 days.
- **Arithmetic.** RFC 9111 suggests at least 31 bits for delta-seconds. In milliseconds, 31 bits last under 25 days, and the whole range needs 50 bits. A 64-bit integer covers it.
- **Out of range.** A fine value outside the range is rejected and the base applies. A valid value still needs checked conversion to timer units: a narrow timer must not silently shorten a retry or lengthen reuse.

## Cache behaviour

1. **Select the policy field.** [RFC 9213 §§2.1–2.3](https://www.rfc-editor.org/rfc/rfc9213.html#section-2.1)
   - A cache that supports targeted fields uses the first valid, non-empty field in its target list. That field displaces Cache-Control and Expires for the response.
   - Put the fallback, the companion and any restrictions together in each field that needs them.
   - An unrecognised dictionary member is ignored. A dictionary parse failure discards the field, and selection continues.
2. **Select the directive.** [RFC 9111 §§4.2.1, 4.2.4](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2.1)
   - In a shared cache, s-maxage takes precedence, even over a fine max-age. Otherwise use max-age, then Expires and the heuristic rules.
   - no-store, private, no-cache and the revalidation directives keep their usual effect.
   - s-maxage prohibits stale reuse by a shared cache, including under stale-while-revalidate. Use max-age in a CDN-targeted policy when a stale window is wanted. [RFC 9111 §4.2.4](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2.4)
3. **Refine only the selected quantity.** The companion replaces its base. It is never added to it. [RFC 9111 §5.2.3](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.2.3)

   | The selected field contains | Upgraded cache with a fine age | Any other cache |
   |---|---|---|
   | Base and companion, e.g. 1 s and 1250 ms | Uses the companion, 1.25 s | Uses the base, 1 s |
   | Base only | Uses the base | Uses the base |
   | Companion only | Ignores the companion and continues with the ordinary rules | Ignores the unknown directive |

   This is the pattern RFC 9111 describes for behavioural extensions, where a new directive modifies an old one sent alongside it. Support can be partial, so send a suitable fallback for each quantity.

For example, the following gives an upgraded CDN 200 ms of freshness and a further 200 ms of stale-while-revalidate. Any other CDN gets zero freshness and no stale window. Other caches see the ordinary policy. A sender choosing a one-second fallback accepts the longer interval at older caches.

```http
Cache-Control: max-age=0
CDN-Cache-Control: max-age=0, max-age-ms=200, stale-while-revalidate=0, stale-while-revalidate-ms=200
```

## Reporting age

Use the RFC 9111 age calculation in milliseconds, without the Date-based apparent age. Date keeps whole-second precision and comes from the origin server's clock, so a cache that took the greater of the two could treat a 200 ms response as stale on arrival. The fine age adds only elapsed times, each measured on one cache's clock, so caches do not need to agree on the time of day. Through several caches, a fill counts the upstream delays once at each cache: the age is overstated, never understated. [RFC 9111 §4.2.3](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2.3)

### Measured through five caches

A simulation runs the prototype as five caches between an origin and a client, and measures how old each response is when it leaves the last cache. [Tests 1 to 4](measurements.md)

| Path delay | Cache-Control | Mean staleness, ms | Max, ms | Origin requests per second |
|---|---|---:|---:|---:|
| None | `max-age=1` | 999 | 1999 | 2 |
| None | `max-age=0, max-age-ms=100` | 48 | 111 | 36 |
| 234 ms round trip | `max-age=1` | 1011 | 1881 | 2 |
| 234 ms round trip | `max-age=0, max-age-ms=500` | 208 | 470 | 6 |

- **Two things change between the rows.** The lifetime is shorter, and age is counted across the tiers. Stock nginx does not apply upstream Age, so the `max-age=1` rows are not what a cache following RFC 9111 would give. The rows do not establish a general gain or a strict bound on delivery age.
- **The cost is origin requests.**
- **A lifetime shorter than the round trip to the origin leaves the last cache nothing to reuse.**
- These runs measure caches on one host, not players.

### Recommended rollout

Send a whole-second fallback with every fine policy. No capability handshake is needed.

| Requirement | Fallback |
|---|---|
| Strict sub-second freshness budget | `max-age=0` |
| A full second is acceptable at older caches | `max-age=1` |

Make the same decision independently for the stale window.

If you also send `Expires`, it is part of the fallback. A cache ignores it when the response has `max-age`, or `s-maxage` at a shared cache; a recipient that does not process Cache-Control uses `Expires` alone. [RFC 9111 §5.3](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.3)

| Response path | What the receiving cache does |
|---|---|
| Any sender → older cache | Uses the existing directives and ordinary Age processing. Fine directives confer no extra permission. |
| Configured origin → upgraded cache, with neither age field present | Starts age_value at zero for that origin exchange, adds request delay and residence, and can select valid paired fine directives. An absent pair from a cache does not qualify. |
| Configured origin → upgraded cache, with an Age field present, including `Age: 0` | No fine age; the whole-second policy applies. The presence of Age implies the response did not come from the origin for this request. If a reverse proxy in front of the application adds Age, configure it as a cache, or leave it out of the fine-age configuration. |
| Upgraded shield → upgraded edge on a known supporting path | Uses the shield's fine age as the upstream age, adds request delay and local residence, and regenerates both Age fields on reuse. |
| Older or unknown hop → upgraded cache | Uses ordinary Age processing and the whole-second policy. Drops any fine-age field on forwarding or reuse. Resumes reporting fine age once it can establish age again, for example by validating directly with the origin. |

**Establishing a supporting path.** [RFC 9111 §5.1](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.1)

- An operator establishes it by configuration, for example in a managed CDN.
- Knowing that the immediate peer is upgraded gives no assurance about caches earlier on the path.
- A fine-age field by itself, or an absent Age field, cannot establish the path.

**Checking the pair.**

- A sender derives both fields from one sample, with `Age = floor(Age-Ms / 1000)`.
- On a supporting path, a recipient requires one valid value of each field and checks that relation. Values repeated on one field line or on several are treated alike. Parameters on `Age-Ms` are ignored.
- If either value is missing, repeated, inconsistent or out of range, the recipient discards the fine sample and applies ordinary Age and policy processing. A direct origin exchange can establish a new estimate.
- An older cache can replay a pair that passes the check. The check supplements the configured path and cannot replace it.

## Operational and security considerations

The draft's Security Considerations section takes each of these in turn. The short version: the extension adds no authority. Every fine value rides on a whole-second base the sender must accept, and a cache uses fine age only where it has been configured to.

| Concern | What limits it | What remains |
|---|---|---|
| **A false or replayed Age-Ms** makes a response look young | Used only from a configured source, over a fully configured path. Unused values are removed. Inconsistent pairs are rejected. Off by default. | A configured source that lies, or a path that changes after configuration. The same is true of Age today. |
| **Stripping the fine fields** | The base applies, which the sender chose and legacy caches use anyway. A missing pair from a cache is never read as age zero. | The base can be longer than the fine value. A sender that cannot accept that sends a base of zero. |
| **A gateway rewrites the base only** | The draft asks rewriters to examine the companion. | An unaware gateway. Affects only caches configured for fine age. |
| **Malformed, mismatched or huge values** | Each has a defined outcome. An invalid companion never invalidates its base. Names are matched in full. | A sender's own mistakes, such as a unit slip. |
| **Clock steps, suspend, snapshots** | A cache must account for the time or stop relying on fine age. The prototype refetches after a restart, a suspend or a wall-clock step over 10 ms. | Events a cache cannot detect, such as a snapshot restore that rolls back every clock. |
| **Origin load** | No more than `max-age=0` allows today. [RFC 5861 §5](https://www.rfc-editor.org/rfc/rfc5861.html#section-5) | Short lifetimes still cost origin requests. See the [measurements](measurements.md). |
| **Tiny retry delays** | Retry-After can already be zero. Clients keep their own minimum and limits. | A client with no limits of its own. |
| **Privacy**: finer timing reveals cache activity | A cache can omit Age-Ms and `ttl-ms` at a boundary. Coarsened age rounds up. [RFC 9211 §6](https://www.rfc-editor.org/rfc/rfc9211.html#section-6) | Response timing itself, as today. |

- **Stale window.** It helps when a request arrives during the window and validation completes in time. It cannot guarantee an uninterrupted stream.
- **Tested.** The [mistakes and misconfigurations](#mistakes-and-unlikely-inputs) in Appendix B have defined outcomes, and most are measured or covered by the prototype's tests.

### Designing for another thirty years

The useful long-term property is a stable unit with an explicit fallback, not a prediction about how fast machines will become. A finer unit later would need its own use case, range and precedence rules; none is proposed now. The 15-digit range is a property of the wire format, not a recommendation to keep responses for millennia, and conversions to timer units need checked arithmetic.

### Spreading the race at the live edge

Freshness precision and refresh scheduling solve different problems. Lowering a lifetime can make a synchronised burst happen more often. Stale-while-revalidate permits bounded stale responses during refresh; it does not by itself collapse concurrent requests or spread refreshes across independent caches. Request collapsing and a shield help with those bursts. [RFC 9111 §4](https://www.rfc-editor.org/rfc/rfc9111.html#section-4) · [RFC 5861 §3](https://www.rfc-editor.org/rfc/rfc5861.html#section-3)

Three options, none of which needs a new field. Only the second has been measured, in [Test 10](measurements.md#test-10-varying-the-lifetime-sent).

**Early revalidation.** Within the last part of a freshness lifetime, a cache selects a few requests to start a refresh, collapses competing work for that cache key, and lets other clients use the response it still may serve. Never randomise expiry past the freshness or stale limits, restart a stale window, or reset Age because a refresh has started. [Vattani, Chierichetti and Lowenstein, 2015](https://cseweb.ucsd.edu/~avattani/papers/cache_stampede.pdf)

**Varying the lifetime sent.** Take ten edge caches behind one shield, on a path with fine age:

- **Fixed value.** Every edge receives `max-age-ms=500`. All ten copies expire at the same instant, whenever each was fetched, so all ten validations reach the shield together.
- **Varied value.** The shield, or the origin, sends each edge a value between 450 and 550. The ten validations arrive across 100 ms.
- **Why milliseconds.** In whole seconds the smallest variation is one second, which is the whole lifetime here.
- **Measured.** From an origin that lowered the value by up to 10%, the largest group of validations in any 10 ms fell from 10 to 4 or 5, for about 5% more requests. Two prototypes, one run each.
- **A sender with an age varies what is left.** A shield's copy has an age. A lifetime lowered to that age or below arrives already stale, and the edge asks again at once: in the first run, lowering by 10% at a shield multiplied edge requests about six times. Lower by a share of the lifetime minus the age sent.
- **Lowering alone at a shield still does not spread the edges.** Each edge that expires early is given the shield's same copy and expires with the others when it does. Requests rose by 18% and 43% and the largest group did not shrink. Varying by 10% in both directions at the shield cut the largest group from 27 and 17 to 6, but a raised value is the origin's to permit.
- **Limits.** Every value sent must be one the sender accepts, so a cache varying a value it received only lowers it, unless its operator also sets the origin policy. Vary the directive, never `Age` or `Age-Ms`. The whole-second base is not varied, so caches that apply the base are not spread. Players reload on the playlist's schedule, not on cache expiry, so any effect on them is indirect.

The same variation can spread caches returning to an overloaded server that sent a cacheable `503`, and clients retrying after `Retry-After-Ms`. A stored error is reused until it expires, even after the server recovers, and a stored `Retry-After-Ms` is the same for every client that receives it. Any random delay a client adds belongs after the Retry-After minimum. The draft's Overload and Error Responses section has the detail.

**A pioneer cohort.** A 0.01% pioneer cohort amounts to 100 viewers out of one million. A pioneer helps other viewers only when they share the same cache key and cache. At a small edge, or with a personalised playlist, there may be no pioneer in a publication interval. A cache-level selection can adapt to the local request rate without exposing viewer identities or creating extra cache variants.

An early refresh can also be too early: a 304 just before publication renews the old representation's freshness and can postpone discovery. Compare refresh jitter against publication-aware requests and LL-HLS blocking playlist reload. A pioneer cannot obtain an unpublished segment. [Apple's blocking playlist reload explanation](https://developer.apple.com/videos/play/wwdc2020/10231/)

## Browsers

Most HTTP is consumed by browsers, so this section states what the proposal asks of them, what it does not, and what objections to expect. [browsers.md](browsers.md) has the detail for each engine.

The facts were read from each engine's source tree on 24 November 2026. They are a source read, not a test.

### Summary

- **Nothing is required of browsers.** A browser has no configured fine-age source, so under the draft it has no fine age and applies the whole-second base, exactly as it does today.
- **Browser users still benefit.** The gain is at the CDN tiers. A page or player receives a fresher response from the edge without any browser change.
- **A sender can keep browsers out of it entirely.** Put the fine policy in `CDN-Cache-Control` and an ordinary policy in `Cache-Control`. The browser then never sees a companion.
- **Support is optional and can come later, or never.** Whether a private cache should use fine values at all is an [open question](#open-question-fine-values-in-a-private-cache).

| | Chromium | Firefox | Safari (WebKit) |
|---|---|---|---|
| **Impact if the browser changes nothing** | None | None | None |
| `max-age=0, max-age-ms=200` today | Stale at once; validates each use | Same | Same |
| `max-age=1, max-age-ms=200` today | Fresh for one second | Fresh for under one second | Fresh for one second |
| `Age-Ms` today | Not read | Not read | Not read |
| `max-age=0.2` today (not proposed) | Network cache ignores the directive; memory cache uses 200 ms | Read as 0; rest of the field unread | Used as 200 ms |
| Time arithmetic | Microseconds | Whole seconds | Floating-point seconds |
| Stored on disk | Times in microseconds; no stored expiry | Expiry in whole seconds | Timestamp in floating point |
| Clock used for age | Wall clock | Wall clock | Wall clock |
| Same-URL requests | Queue behind one fetch, up to 20 s | Wait for one revalidation, up to 20 s | No general coalescing found |
| Request directives honoured | `no-cache`, `max-age=0` only | `max-age`, `min-fresh`, `max-stale` | `max-age`, `min-fresh`, `max-stale` |
| `stale-while-revalidate` | Since Chrome 75 | Since Firefox 68 | Since Safari 14 |
| Acts on `Retry-After` | A few internal services only | Not in the network stack | No handling found |
| Cache partitioned by site | Since Chrome 86 | Since Firefox 85 | Yes |
| Script timer resolution | 100 µs; 5 µs when isolated | 1 ms; 20 µs when isolated | 1 ms; 20 µs when isolated |
| **Likely areas affected by opt-in support** | Both parsers, selection, age accounting and validation | Parsers, storage, comparisons and age accounting | Parser, selection, request delay and age accounting |
| **Work to keep a fine age** | Elapsed-time accounting | The above, plus elapsed-time accounting | Elapsed-time accounting and request delay |
| **Most likely objection** | Two parsers to keep in step; little local benefit | Cost of leaving whole seconds | Already accepts a fraction; why a new name? |

"Isolated" means cross-origin isolated. "Elapsed-time accounting" is the draft's rule that a cache relying on fine age accounts for time without interruption; all three use the wall clock today. Firefox truncates the current time to whole seconds, so `max-age=1` gives it between zero and one second of reuse, depending on when in the second the response arrives. That is our inference from the code, not a test.

### What the three have in common

- **No local stampede in Chromium and Firefox.** They serialise same-URL requests behind one fetch. A short lifetime means more validations over time, not a burst. WebKit is the exception: we found no general coalescing of identical requests in its network cache.
- **Queued requests can outlive the lifetime.** A request that waited behind a slow fetch may find a 200 ms response already stale and fetch again. That is correct behaviour. A lifetime shorter than the fetch time gives no local reuse, as the [five-cache measurement](measurements.md) showed for a CDN.
- **Sub-second lifetimes do not re-fetch page resources.** An image or script already used by the page is reused from memory whatever its lifetime. The companions matter only for resources fetched repeatedly by script, such as a live playlist read with `fetch()`.
- **Retry-After-Ms asks nothing of browsers.** They barely act on Retry-After. Its audience is HTTP libraries and API clients.
- **Media.** Players built on Media Source Extensions fetch playlists through `fetch()` or XHR and so use the HTTP cache.

### Likely objections and answers

| Objection | Answer |
|---|---|
| "We have no roadmap time for this." | None is needed. Deployment starts at origins and CDNs and does not wait for any browser. |
| "A browser cache rarely reuses anything within a second. Where is the user benefit?" | Agreed for the local cache. The benefit reaches users through the CDN. We do not claim a browser-cache benefit. |
| "Age from the network cannot be trusted." | The draft agrees. A cache without a configured source ignores `Age-Ms`, which is every browser by default. |
| "Finer age is a timing side channel." | `Age-Ms` is not readable by cross-origin script unless the server exposes it. Caches are partitioned by site. Script timers already resolve 5 µs to 1 ms, and response timing reveals cache state today. |
| "`max-age-ms` is visible to cross-origin script, because Cache-Control is safelisted." | True. It reveals a policy the sender chose to publish, as `max-age` does. A sender that minds uses a targeted field. |
| "More validations cost battery and data." | The request rate is set by the page's script, not by the cache. With a base of zero, browsers already validate every use. |
| "Another parser path to keep consistent and test." | Only for an engine that opts in. The proposal would need to bring web-platform tests for the HTTP cache with it. |
| "A page could use tiny lifetimes to make users hammer a server." | A page can already do that with `no-cache` or a query string. The companion grants nothing new. |
| "Why not `max-age=0.2`?" | Eleven implementations give it four different outcomes, and a strict parser may fall back to a heuristic lifetime far longer than intended. [Survey](#what-implementations-do-today) |

### Why a browser might want it later

- **Live playback in the page.** A player polling a playlist through `fetch()` could reuse a response across frames or workers of one site for a few hundred milliseconds. This is a hypothesis; we have not measured it.
- **Developer tools.** Showing `Age-Ms` and `ttl-ms` in a network panel costs little and helps people debug CDN behaviour.
- **Interoperable fractions.** One engine already accepts a fractional `max-age`. A defined companion gives sites a portable way to say the same thing.

### Open question: fine values in a private cache

The rule that limits fine age to a configured path suits a CDN. A browser has no such configuration, so today's draft gives its cache nothing. The options:

| Option | Effect | Assessment |
|---|---|---|
| **Leave as is** (recommended for now) | Browsers apply the base without opting in. | Keeps the current scope; potential benefits are at supporting cache tiers. |
| Conservative allowance for truncation | Add an allowance to ordinary Age before considering a fine lifetime. | An allowance for one truncation does not bound hidden residence across an unknown path. It needs a separate correctness argument and is not specified here. |
| Origin vouches for the path | Some signal that every cache on the path keeps fine age. | Most useful to browsers. Hard to make trustworthy: a secured connection and a consistent pair do not prove it. |

We recommend leaving the draft as is and asking the browser teams whether they want more.

## Questions for the working group

- **For browser implementers:** is "no change required, base applies" acceptable as the default? Would you want a private cache to use fine values, and under which of the options above?
- Where do you need to communicate a fractional-second lifetime between independently implemented caches? What resolution does the application need?
- How do you establish that every cache on a path updates age? Would the whole-second fallback work where you cannot establish that?
- Should Retry-After and Prefer `wait` stay in this document or move to their own?

Per-tier age, validation outcomes and playlist discovery times would help quantify the effect on players.

The [Internet-Draft](../draft-seddon-httpbis-subsecond-freshness.md) specifies the grammar, ranges, duplicate handling and registration of the names. [RFC 9111 §5.2.4](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.2.4) · [IANA HTTP field registry](https://www.iana.org/assignments/http-fields/)

## Acknowledgements

The author used Claude and OpenAI Codex to research RFC references, draft and edit the text, and explore how the proposed extensions would behave in mixed cache deployments.

## Appendix A. Other time-related fields

We searched the current HTTP RFCs for whole-second durations and timestamps.

- **Who uses delta-seconds.** RFC 9111 defines it. RFC 5861, RFC 7240, RFC 6797, RFC 7838 and RFC 9163 import it. RFC 6265 uses the name for a value that can be negative.
- **Own rules.** Retry-After, Web Push TTL and Cache-Status ttl define whole seconds separately.
- **No durations.** HTTP/2 and HTTP/3 define no cache durations of their own. [RFC 9113](https://www.rfc-editor.org/rfc/rfc9113.html) · [RFC 9114](https://www.rfc-editor.org/rfc/rfc9114.html)
- **Resolution.** Every field below that carries a time has a resolution of one second. None accepts a fraction.
- **Coverage.** The proposal gives a companion to every duration in RFC 9111, RFC 5861 and RFC 9211, and to Retry-After and Prefer `wait`. Each companion keeps the meaning of its base, including who measures the interval and when it starts.

The [IANA cache directive registry](https://www.iana.org/assignments/http-cache-directives/) lists the current cache directives.

| Field or directive | Current resolution | Treatment | Reason |
|---|---|---|---|
| Age, response max-age, s-maxage, stale-while-revalidate | 1 s, delta-seconds | In scope, `-ms` companions and `Age-Ms` | These determine how a freshness lifetime is shared between caches. [RFC 9111 §§5.1, 5.2.2](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.1) · [RFC 5861 §3](https://www.rfc-editor.org/rfc/rfc5861.html#section-3) |
| stale-if-error | 1 s, delta-seconds | In scope, `stale-if-error-ms` | Bounds staleness after a qualifying error, independently of the background-validation window. It can appear in requests and responses. [RFC 5861 §§3–4](https://www.rfc-editor.org/rfc/rfc5861.html#section-4) |
| Request max-age, min-fresh, max-stale | 1 s, delta-seconds | In scope, `-ms` companions | A player can ask for a playlist no older than 500 ms. The companions preserve the distinction between a maximum age, a minimum remaining lifetime and an acceptable amount of staleness. Bare max-stale has no numerical limit. [RFC 9111 §5.2.1](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.2.1) |
| Cache-Status ttl | 1 s, signed Integer | In scope, `ttl-ms` | Diagnostic. It shows the remaining fine lifetime at each tier. Its value must be able to go negative once stale. [RFC 9211 §2.4](https://www.rfc-editor.org/rfc/rfc9211.html#section-2.4) |
| Retry-After, Prefer wait | 1 s, HTTP-date or delay-seconds for Retry-After, delta-seconds for wait | In scope, `Retry-After-Ms` and `wait-ms`, separable | Not caching, but the same whole-second limit, and finer `wait` was requested in 2019. Retry-After can be a date or a minimum delay. The companion carries a delay, and the sender keeps the whole-second value no earlier so that older clients do not retry early. Prefer wait expresses the client's waiting budget. [RFC 9110 §10.2.3](https://www.rfc-editor.org/rfc/rfc9110.html#section-10.2.3) · [RFC 7240 §4.3](https://www.rfc-editor.org/rfc/rfc7240.html#section-4.3) |
| Alt-Svc ma | 1 s, delta-seconds | Review separately | A related lifetime that consumes response age but governs an alternative service advertisement. [RFC 7838 §3.1](https://www.rfc-editor.org/rfc/rfc7838.html#section-3.1) |
| immutable | None, no argument | No change needed | Already applies for the calculated freshness lifetime. It takes no duration argument. [RFC 8246 §2](https://www.rfc-editor.org/rfc/rfc8246.html#section-2) |
| Date, Expires | 1 s, HTTP-date | Out of scope | A finer Expires would need a new date format, a finer Date to subtract from it, and clocks agreed to the millisecond. A fractional Expires sent today is invalid and is treated as already expired. A relative lifetime with a fine age gives every cache the same expiry instant without any of these, and max-age already overrides Expires. [RFC 9110 §5.6.7](https://www.rfc-editor.org/rfc/rfc9110.html#section-5.6.7) · [RFC 9111 §5.3](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.3) |
| Last-Modified and date-based conditionals | 1 s, HTTP-date | Out of scope | Use distinct strong ETags for distinct manifest revisions within a second. [RFC 9110 §8.8](https://www.rfc-editor.org/rfc/rfc9110.html#section-8.8) |
| Strict-Transport-Security max-age, Expect-CT max-age, Set-Cookie Max-Age | 1 s, delta-seconds. Cookie Max-Age can be negative | Out of scope | Security policy and cookie retention have their own expiry rules. Zero can remove existing state. Each would need a separate compatibility analysis. [RFC 6797 §6.1.1](https://www.rfc-editor.org/rfc/rfc6797.html#section-6.1.1) · [RFC 9163 §2.1.3](https://www.rfc-editor.org/rfc/rfc9163.html#section-2.1.3) · [RFC 6265 §5.2.2](https://www.rfc-editor.org/rfc/rfc6265.html#section-5.2.2) |
| Web Push TTL | 1 s, `1*DIGIT` | Out of scope | It bounds how long a push service retains a message for an offline device. [RFC 8030 §5.2](https://www.rfc-editor.org/rfc/rfc8030.html#section-5.2) |
| Signature `created` and `expires`, Structured Fields Date | 1 s, Integer UNIX time and SF Date | Out of scope | These bound how long a signature is accepted. They do not affect cache freshness. RFC 9421 states that sub-second precision is not supported, and a Date with a fraction fails to parse. [RFC 9421 §2.3](https://www.rfc-editor.org/rfc/rfc9421.html#section-2.3) · [RFC 9651 §3.3.7](https://www.rfc-editor.org/rfc/rfc9651.html#section-3.3.7) |

## Appendix B. Boundary cases and mistakes

The draft's Examples and Serving Stale Responses sections give the boundaries. Three are worth their reasons here. They assume a fine age, no other restriction on reuse, and no permission to serve stale other than stale-while-revalidate. [RFC 9111 §4.2](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2) · [RFC 5861 §3](https://www.rfc-editor.org/rfc/rfc5861.html#section-3)

| Input or event | Expected outcome |
|---|---|
| Lifetime 200 ms, window 200 ms | Fresh at 199 ms. Stale at 200 ms, when a request can trigger background validation. Still servable at 399 ms. Not servable at 400 ms. |
| Lifetime 25 ms on a 100 ms clock | Round durations down and age up. Rounding this lifetime up to 100 ms could permit 75 ms of unintended reuse. If the cache cannot establish freshness, validate. RFC 9111 already takes the earlier time when a cache's clock is coarser than an Expires date. [RFC 9111 §4.2](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2) |
| 304 after validation | Update stored metadata and recalculate age from the validation exchange. Discard the previous fine-age sample. If the 304 replaces a policy field, use only pairs in the replacement. [RFC 9111 §4.3.4](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.3.4) |
| 304 generated by a cache from a stored response | Send `Age`, and `Age-Ms` where a 200 would carry it. The fields RFC 9110 requires on a 304 do not include `Age`, and a 304 with a new `Date` and no `Age` reads as age zero. [RFC 9110 §15.4.5](https://www.rfc-editor.org/rfc/rfc9110.html#section-15.4.5) |
| 304 from a configured cache without a usable age pair | Keep the previous fine age; do not restart it. The response serves the request that validated it and is no fresher afterwards. |

### Mistakes and unlikely inputs

Most of these would be accidents. Each has a defined outcome, and the prototype's tests cover the ones marked ✓. [Measured examples](measurements.md#test-6-mismatched-and-malformed-pairs)

| Input | Likely cause | Outcome | Why |
|---|---|---|---|
| `max-age=60, max-age-ms=200` ✓ | Companion added, base not lowered | 200 ms on a supporting path. 60 s everywhere else. | The base is the policy the sender accepts from every other cache. A cache cannot tell intent from error. |
| `max-age=1, max-age-ms=2000` ✓ | Deliberate, or a slip | 2 s on a supporting path. 1 s elsewhere. | The values are independent. Supporting caches reuse for longer, as asked. |
| `max-age=0, max-age-ms=86400000` ✓ | Deliberate: no reuse at older caches | One day on a supporting path. No fresh lifetime elsewhere. | Same reasoning. This is no different from a long `max-age` today. |
| `max-age=1, max-age-ms=1000` ✓ | Wanting exact accounting | One second, counted in milliseconds. | Legal, and useful: in nginx it halved the measured staleness. |
| `max-age-ms=300` meant as seconds | Unit slip | 300 ms where used; potentially much more origin traffic, depending on demand and coalescing. | The name carries the unit. A cache cannot detect it. Typing `max-age=0` by mistake has the same exposure today. |
| `max-age-ms=200` with no `max-age` ✓ | Base forgotten | Companion ignored. RFC 9111 applies as if it were absent. | Never treated as zero or as a lifetime on its own, so older and newer caches agree. |
| Base in Cache-Control, companion in CDN-Cache-Control | Split across fields | Companion ignored. | A pair must be in the same field. |
| `s-maxage=1, max-age=0, max-age-ms=200` ✓ | Stale `s-maxage` left in place | Shared caches use one second. | `s-maxage` takes precedence at a shared cache, as in RFC 9111. Its own companion was not sent. |
| `max-age=0, max-age-ms=0200` ✓ | Zero padding | 200 ms. | The grammar is one to fifteen digits. |
| `+200`, `200ms`, `0.2`, `"200"`, empty, 16 digits ✓ | Typos, other formats | Companion ignored, base applies. | An invalid companion never invalidates its base. |
| `Age: 1` with `Age-Ms: 175` ✓ | Old cache rewrote Age only | No fine age. Whole-second policy applies. | The pair is inconsistent, so neither is trusted for fine accounting. |
| `Age-Ms` larger than the lifetime ✓ | Slow path | Stale on arrival. The cache validates. | Age is counted, not reset. |
| `Retry-After: 120` with `Retry-After-Ms: 5` | Unit slip | Supporting clients may retry after 5 ms. Others wait 120 s. | The server chose both values. A client can apply its own minimum delay. |
| Request `max-age=0, max-age-ms=0` at high rate | Abuse | Forces validation, as `max-age=0` does today. | No new capability. The prototype ignores request directives unless enabled. |

Deployment mistakes, [measured in test 7](measurements.md#test-7-misconfigured-paths):

| Mistake | Outcome | What limits it |
|---|---|---|
| An older cache inside a path configured as supporting | Fine accounting can understate residence. Measured: 2152 ms where 200 ms was asked, with `max-age=1`. | In our run, the time the base let the older cache hold the response. With `max-age=0` we measured no excess. Not a general limit: a faulty source can understate age by more. |
| A gateway rewrites `max-age` to 0 and leaves `max-age-ms=3600000` | Supporting caches read one hour. | Not contained by caches. The draft asks a rewriter to examine the companion too. Not measured. |
| An intermediary strips Age-Ms from `max-age=60, max-age-ms=200` | 60 s downstream. | Falling back restores the base, which is not always shorter. The sender must accept its base. |
| No cache configured as hearing the origin | No fine age anywhere. Every cache uses the base. | The prototype reads a missing age pair as zero only at the cache configured as hearing the origin. The cost is load, not age. |
| Every cache configured as hearing the origin | Incorrect sender classification. Origin mode can establish zero only when both age fields are absent; a received pair instead causes fallback in this mode. | The run does not establish safety for this configuration. Misclassified cache responses without age fields can be treated as origin exchanges. |
| `max-age=0, max-age-ms=1` | Almost nothing is reused. A quarter of requests reached the origin. | The same exposure as `max-age=0` today. |
| Lifetime shorter than the round trip to the origin | Stale on arrival. Nothing reused at the far cache. | Age is counted. See [test 3](measurements.md#test-3-a-lifetime-shorter-than-the-path). |
| Wall clock stepped back at a cache | The prototype detects a step over 10 ms and fetches again. | A smaller step extends reuse by its size. Unit tested; no real clock was stepped. |

- **No consistency rule between the two values.** A rule such as "the base must not exceed the companion" would catch the first row, and would also forbid an origin that wants 5 seconds at older caches and 200 ms at newer ones. We left the values independent and put the check on the sender.
- **A repeated companion is ignored**, even when the values agree, and the base applies.

## Appendix C. Alternative encodings

We favour integer milliseconds in both policy fields for a first specification. The same bounded integer works in each. The draft's Alternatives Considered appendix covers an explicit unit, a finer unit, one general mechanism and a targeted-field parameter; the two below are the ones the survey bears on.

| Alternative | Example | Advantage | Why we did not choose it |
|---|---|---|---|
| Explicit unit | `max-age-fine="1250ms"` | Can express `"500us"` | Needs a unit grammar, conversion and a range for each unit. No use case below 1 ms has been identified. |
| Decimal seconds | `max-age=0.2` | No new names | No safe fallback at older caches |
| Inline Age fraction | `Age: 1; ms=175` | An older cache replaces both readings together | Invalid today, so a recipient may ignore the whole field |
| Targeted-field parameter | `max-age=0;ms=200` | No orphan companions | Cache-Control has no parameter syntax |

### Decimal seconds

Writing `max-age=0.2` has no safe fallback. [RFC 9111 §4.2.1](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.2.1) · [RFC 9213 §2.1](https://www.rfc-editor.org/rfc/rfc9213.html#section-2.1)

| Recipient | Outcome |
|---|---|
| Cache-Control parser | The value fails the delta-seconds grammar. RFC 9111 encourages treating a response with a non-integer max-age as stale. |
| Targeted-field parser | The value parses as a Decimal. RFC 9213 says implementations should not consume a max-age with a decimal value. |
| A recipient that truncates | Sees zero |

Deployed implementations do all of these and more. Of the eleven we read, WebKit and Chromium's memory cache use the fraction, four read zero, four ignore the directive, including Chromium's network cache, and nginx and Souin decline to store the response. [Survey](#what-implementations-do-today)

None of these lets the origin choose a one-second fallback. A separate companion leaves the base valid for every recipient.

### Encoding Age

When an older cache serves a stored response without validation, it replaces the entire Age field. An inline fraction would be removed with it. A separate companion can survive that replacement and become outdated. [RFC 9111 §4](https://www.rfc-editor.org/rfc/rfc9111.html#section-4)

The constraint is the grammar. Age accepts one non-negative integer in seconds. For an estimated age of 1.175 seconds, consider these encodings. [RFC 9111 §§5.1–5.2](https://www.rfc-editor.org/rfc/rfc9111.html#section-5.1)

| Encoding | Effect during rollout |
|---|---|
| Separate fields, `Age: 1` and `Age-Ms: 1175` | Every older recipient keeps a valid reading. An upgraded recipient needs confidence that the fine reading was updated along the path. |
| Inline parameter, `Age: 1; ms=175`, or decimal, `Age: 1.175` | Keeps the readings together, but both spellings are invalid today. A cache following the recommended error handling ignores the entire field and loses the one-second reading. |
| Extra list member, `Age: 1, 1175` | A recipient following the list-recovery rule uses the first member. That rule handles malformed input. Generating a list would require changing the singleton grammar and relying on recovery across deployed caches. |

We favour the separate field for rollout. Evidence about how existing caches parse and regenerate Age would help the WG assess whether an inline encoding merits further work.

## Prototype conformance

The conformance and evidence table for the nginx prototype has moved to [prototype.md](prototype.md#prototype-conformance). This heading stays so that existing links still land somewhere useful.
