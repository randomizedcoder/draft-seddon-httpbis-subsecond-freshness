# Notes from the prototypes

Dave Seddon · Companion to the [explainer](explainer.md) and the [Internet-Draft](../draft-seddon-httpbis-subsecond-freshness.md)

A prototype for nginx implements the companions for ordinary Cache-Control. It is the `http-cache-millisecond-freshness` branch of a fork. [Branch](https://github.com/randomizedcoder/nginx/tree/http-cache-millisecond-freshness) · [Build and demo](https://github.com/randomizedcoder/nginx/tree/http-cache-millisecond-freshness/contrib/subsecond-cache) · [Integration tests, on a matching branch of an nginx-tests fork](https://github.com/randomizedcoder/nginx-tests/tree/http-cache-millisecond-freshness)

Results from running it are in [measurements.md](measurements.md). A [second prototype](#a-second-prototype-apache-traffic-server) is in Apache Traffic Server.

## Current source and historical checks

Source inspected on 6 December 2026: nginx `ba93e9689fbd0e13648d14b4e9c2ae9bc539af7f`, Traffic Server `e7d81b18c7c0f74de8d223e58c5d6079cf9bf087`, both on `cache-fine-jitter`. The feature tables below include the later 304 changes and identify outstanding gaps. Test counts and benchmark figures are historical observations at their named revisions, not checks rerun for this documentation pass.

nginx provides variables for composing `ttl` and `ttl-ms`; Traffic Server does not implement that diagnostic. Neither consumes Retry-After-Ms or wait-ms. The [development history](prototype-history.md) records mistakes and corrections separately from the rules.

## What nginx needed

At nginx `9198f9a28f58b8afc8c06817f51175b4fbeea786`, the production-code/build-list diff against `2e8440bcdc438f0f1cd03da778a3843ddb3c86d9` adds 734 lines and removes 19 across seven files. This is a measured prototype diff, not an estimate for another implementation. The tests are three new files in the nginx test suite, and are skipped on a binary without the change. Most of it is one new file. Everything is off unless configured.

| Area | Change | Lines added |
|---|---|---|
| [`ngx_http_cache_fine.c`](https://github.com/randomizedcoder/nginx/blob/http-cache-millisecond-freshness/src/http/ngx_http_cache_fine.c) (new) | Parse paired directives, establish fine age, emit `Age` and `Age-Ms`, merge a 304, evaluate request directives | 489 |
| [`ngx_http_file_cache.c`](https://github.com/randomizedcoder/nginx/blob/http-cache-millisecond-freshness/src/http/ngx_http_file_cache.c) | Millisecond expiry on read. Cache file version 6 keeps birth, deadline and both stale windows in milliseconds | 79 |
| [`ngx_http_upstream.c`](https://github.com/randomizedcoder/nginx/blob/http-cache-millisecond-freshness/src/http/ngx_http_upstream.c) | Call the new handler, keep the 304 headers, two ttl variables | 70 |
| [`ngx_http_cache.h`](https://github.com/randomizedcoder/nginx/blob/http-cache-millisecond-freshness/src/http/ngx_http_cache.h) | Fine-entry fields and elapsed-time comparisons | 61 |
| [`ngx_http_proxy_module.c`](https://github.com/randomizedcoder/nginx/blob/http-cache-millisecond-freshness/src/http/modules/ngx_http_proxy_module.c) | Two directives | 30 |
| `ngx_http_upstream.h`, `auto/sources` | Four fields, one build line | 5 |

Operators see two directives and two variables, `$upstream_cache_ttl` and `$upstream_cache_ttl_ms`:

```nginx
proxy_cache_fine_time    origin;   # off | origin | trusted
proxy_cache_fine_request on;       # honour request max-age-ms and min-fresh-ms
```

The freshness decision is the existing one with a millisecond clock:

```c
if (now < deadline) {
    return NGX_HTTP_CACHE_HIT;
}

if (now - deadline < window) {
    return NGX_HTTP_CACHE_UPDATING;
}

return NGX_HTTP_CACHE_EXPIRED;
```

Choosing between a companion and its base is one expression. The request directives reduce to two comparisons:

```c
lifetime = v[base + 1] >= 0 ? v[base + 1] : v[base] * 1000;

return (max_age < 0 || age <= max_age)
       && (min_fresh < 0 || remaining >= min_fresh);
```

## Prototype conformance

This is the canonical detailed status table for the nginx experiment. Its original baseline was checked
against source revision `9198f9a28f58b8afc8c06817f51175b4fbeea786` on
25 November 2026. The working tree also has a benchmark-harness modification;
it does not change production cache behavior. A feature being implemented
or a case passing is not a claim of complete conformance.

| Draft behavior | Prototype behavior | Evidence and remaining limit |
|---|---|---|
| Paired response freshness and stale durations, preserving restrictions | Four response companions in ordinary Cache-Control, opt-in, for eligible 200 responses | Header cases and layered runs reported. Not every status or policy combination is covered. |
| Configured origin/cache roles; consistent age pair | `origin` starts at zero only without either age field; `trusted` requires the pair; generation uses one age estimate | Mixed-path and forwarding cases reported. A consistent pair cannot establish path trust. At an `off` boundary configure `proxy_hide_header Age-Ms` too. |
| Account for all elapsed time or cease relying on fine age | Wall-clock deadlines with a wall-minus-monotonic guard; refetch after restart or offset movement greater than 10 ms | Partial: smaller clock errors and coordinated snapshot rollback remain. Arithmetic vectors and restart integration are reported; no real clock-step experiment is reported. |
| Valid Structured Fields Integer Item parameters on Age-Ms | Parameterised Age-Ms is rejected | Known conformance gap, yielding base fallback instead of fine selection. |
| Fine stale windows with any eligible freshness source, including Expires | Fine policy needs an explicit max-age or s-maxage lifetime | Known gap for Expires-only freshness. |
| A fine directive is used only with a valid base | An invalid s-maxage drops fine policy for the whole response, even when a valid max-age and max-age-ms pair is present | The whole-second policy applies. Read from the code; no test row. |
| Response companions in selected targeted fields | No targeted-field implementation | Not implemented; ordinary Cache-Control evidence does not cover RFC 9213 policy selection. |
| Four request companions where fine age is available | max-age-ms and min-fresh-ms, behind `proxy_cache_fine_request`; max-stale-ms and stale-if-error-ms absent | Partial support. Stock nginx ignores request Cache-Control; opt-in behavior is tested separately. |
| Age-Ms not generated by default; no finer than the clock readings used | From revision `1c012f600`: clock read for each fine decision; `proxy_cache_fine_age_header`, default `off`; negative age refused; `$upstream_cache_fine_status` and an `info` log line, at most one a second for each reason, say why fine age was not used | 79 header cases and 326 integration tests on 27 November, including `timer_resolution 100ms`. Revision `9198f9a28` had neither behaviour. The tests are at nginx `277ed1967` and nginx-tests `1e94e77`, and each fails when its fix is removed. Later revisions on the branch let `proxy_cache_fine_age_header` take a variable, so that the field goes only to chosen recipients, and keep a fine entry across a restart; their rows are in the nginx README. Request delay includes connect time, which overstates age. |
| Cache-Status ttl-ms with its base | Variables let the operator compose the pair | Deployment must format and expose the diagnostic appropriately; it is not used as age input. |
| Recompute policy and age on 304 validation | Merge metadata and serve validated body. From revision `694bc608c` the fine disk entry is updated in place when the stored `Date` and `Cache-Control` keep their length; otherwise it is retired and the next request refills | 10 validation rows, each with an origin-request count. Later revisions make the update one write. The refill is a prototype cost, not an RFC requirement. On the `cache-fine-jitter` branch, a 304 from a `trusted` upstream without a usable age pair keeps the stored age, and an entry stored with a base of `max-age=0` can answer a conditional request with 304. |
| Retry-After-Ms and Prefer wait-ms | Forwarded untouched by nginx | No nginx consumption or native curl implementation. The separate application adapter is not cache-interoperability evidence. |

Reported checks from the prior host session: 51 native header cases, boundary
and request-directive tables, 110 feature integration tests and 370 tests in
the broader proxy-cache suite, with the long cache-manager case skipped.
The matching nginx-tests revision is
`6b2428453fe42934193e7c8b04391ed30f27d768`. No code tests were rerun for this
document pass. Application measurements and their provenance are recorded
separately in [measurements.md](measurements.md#revisions-and-retained-results).

## A second prototype: Apache Traffic Server

A second prototype implements the same behaviour in Apache Traffic Server, on the `http-cache-millisecond-freshness` branch of a fork. [Branch](https://github.com/randomizedcoder/trafficserver/tree/http-cache-millisecond-freshness) · [Tests and harness](https://github.com/randomizedcoder/trafficserver/tree/http-cache-millisecond-freshness/contrib/subsecond-cache) · [Results](measurements.md#test-9-a-second-implementation-apache-traffic-server)

It shares no code with the nginx prototype. It has the same author, so it is a second implementation of one reading of the draft, not an independent one.

- **Size.** Against Traffic Server `8ea65cd31e9b47b5a8e06c9a2e4c7e4d988c6754`: five new source files of 1,667 lines, and 308 lines added across 26 existing source files. Measured on the working tree later committed as `060d003e0`.
- **Configuration.** Three records, all off by default and settable per remap rule: `proxy.config.http.cache.fine_time` (off, origin, trusted), `fine_age_header` and `fine_request`.
- **Lifetime variation.** Both prototypes can vary the millisecond lifetimes they send: `cache_fine_jitter` in nginx, and the records `fine_jitter` and `fine_jitter_both` in Traffic Server. They were developed on the `cache-fine-jitter` branch of each fork, reviewed as [nginx #14](https://github.com/randomizedcoder/nginx/pull/14), [nginx-tests #2](https://github.com/randomizedcoder/nginx-tests/pull/2) and [trafficserver #2](https://github.com/randomizedcoder/trafficserver/pull/2), and merged into `http-cache-millisecond-freshness` on 9 December 2026.
- **Date and delay across tiers.** Tests that a fine age does not use `Date` (skewed, truncated, absent, unparseable, and with scripted HLS players) and that each tier counts the delays above it are on the `fine-age-clocks` branch of each fork, reviewed as [nginx #15](https://github.com/randomizedcoder/nginx/pull/15), [nginx-tests #3](https://github.com/randomizedcoder/nginx-tests/pull/3) and [trafficserver #3](https://github.com/randomizedcoder/trafficserver/pull/3). Neither prototype's cache code changed: neither read `Date` for a fine age. [Test 10](measurements.md#test-10-varying-the-lifetime-sent)
- **Storage.** The millisecond parts of the stored times fit in two unused words of the cache's entry header, so the entry size is unchanged. The cache version rises by one; entries from the older version are read as whole-second entries.
- **Stale windows.** Applied by the `stale_response` plugin, through one new plugin API call that returns the fine age, lifetime and windows.

Rows follow the [conformance table](#prototype-conformance) above. Checks below were recorded on 3 December 2026 against that working tree; the 304 row also describes the later jitter branch.

| Draft behavior | Traffic Server prototype | Evidence and remaining limit |
|---|---|---|
| Paired response freshness and stale durations, preserving restrictions | Four response companions, opt-in, for eligible 200 responses | Unit tables and integration rows. Not every status or policy combination is covered. |
| Configured origin/cache roles; consistent age pair | As nginx: `origin` starts at zero only without either age field; `trusted` requires the pair. A received `Age-Ms` is removed whenever fine time is on | Chains with nginx in both orders, in [Test 9](measurements.md#test-9-a-second-implementation-apache-traffic-server). |
| Account for all elapsed time or cease relying on fine age | Wall-minus-monotonic guard of 10 ms; an entry is kept across a restart and refused after a clock step. Age is rounded up, and lifetimes down, to the resolution of the clock read | Partial, as nginx. Integration rows run in a time namespace with a shifted clock, and on the coarse clock. On a platform without a monotonic clock or a 64-bit `time_t` it logs an error and uses whole seconds; it does not refuse to start. |
| Valid Structured Fields Integer Item parameters on Age-Ms | Accepted | Unit rows. |
| Fine stale windows with any eligible freshness source, including Expires | Fine policy needs an explicit max-age or s-maxage lifetime | Known gap, as nginx. |
| Response companions in selected targeted fields | Read from the targeted field Traffic Server selects; pairing never crosses fields | Unit and integration rows. |
| Four request companions where fine age is available | max-age-ms, min-fresh-ms and max-stale-ms, behind `fine_request`; stale-if-error-ms absent | Partial support. There is no list of trusted requesters. |
| Age-Ms not generated by default; no finer than the clock readings used | `fine_age_header`, default off, per remap rule and not per request. A log field and six counters say why fine age was or was not used | Integration rows. |
| Cache-Status ttl-ms with its base | Not implemented | Gap. |
| Recompute policy and age on 304 validation | Policy and age are recomputed from the validation exchange | Integration rows, each with an origin-request count. Unmodified Traffic Server puts no `Age` on a 304 it answers from a stored response; a cache behind it then took the response as new and reused one for 4.5 s on a 2 s lifetime. On the `cache-fine-jitter` branch the 304 carries `Age` and `Age-Ms`, and a 304 without them keeps the stored age. |
| Retry-After-Ms and Prefer wait-ms | Forwarded untouched | Not consumed. |

Checks on 3 December 2026: 761 assertions in four unit suites, 82 integration rows against real servers, also passing with the server on a coarse clock, and 27 deliberate mistakes each caught by at least one row. Traffic Server's own suite passed 1,494 of 1,494. Every table row is marked positive, negative, boundary or corner, and a suite fails if a kind is missing.

- **Requests waiting on a refresh poll; they are not woken.** With short lifetimes the operator has to turn on waiting and set the retry interval well below the lifetime. The prototype's README gives the settings.
- **What differed from nginx.** Traffic Server reads the clock in whole seconds for freshness, so the fine code reads the clock itself. Its freshness test treats an age equal to the lifetime as fresh; the fine path uses the draft's rule, fresh while age is below the lifetime.

## What took the effort

Integer parsing and the expiry comparisons were straightforward. Most of the work concerned when a response may be reused, which age belongs to the stored representation, and how both survive validation or a restart. These cases exercise those decisions.

**Headers arrive in a different order.** [nginx cache-control tests](https://github.com/nginx/nginx-tests/blob/master/proxy_cache_control.t)

- Collect all lines of the selected policy before deciding reuse.
- Match complete directive names and respect quoted commas.
- Test a pair split over two lines, then add unqualified `no-cache` on a third. The pair refines a lifetime, but reuse still requires validation.
- The existing nginx tests also reverse Cache-Control and Expires and exercise an overflowing max-age.

**Only the stale window needs finer resolution.** [RFC 5861 §§3–4](https://www.rfc-editor.org/rfc/rfc5861.html#section-3) · [nginx concurrent and error cases](https://github.com/nginx/nginx-tests/blob/master/proxy_cache_use_stale.t)

- Calculate freshness by the usual rules, including Expires. Then apply a paired stale window at that expiry, subject to the usual restrictions.
- Under the draft, a response can have a 200 ms stale window even if it has no max-age directive. Neither prototype does this yet: both need an explicit max-age or s-maxage, as the tables above record.
- A slow or failed background request does not restart the window.
- Check any stale-if-error permission independently.

**A 304 changes cache policy.** [RFC 9111 §4.3.4](https://www.rfc-editor.org/rfc/rfc9111.html#section-4.3.4) · [nginx revalidation tests](https://github.com/nginx/nginx-tests/blob/master/proxy_cache_revalidate.t) · [nginx variant tests](https://github.com/nginx/nginx-tests/blob/master/proxy_cache_vary.t)

- Identify the stored responses covered by the validator, merge the 304 fields, then recalculate policy and age.
- An omitted Cache-Control preserves the stored policy. A replacement containing only `max-age=0` removes the old fine lifetime.
- Use timing from the validation exchange even when the body stays on disk.
- Test two Vary variants with distinct strong ETags, so that a validation for one cannot freshen the other.

**A cache reloads a stored response.**

- Measure residence with a monotonic clock where available. Age includes downtime.
- If a restart, clock step or change of cache format makes elapsed time uncertain, validate before relying on fine freshness again. A restart at age 190 ms cannot grant a new 200 ms lifetime.
- Implementations can choose how to record this information.

## Where curl fits

libcurl does not maintain an HTTP representation cache. An application can already send the companion request directives and read the response fields through its existing header APIs. Consequently, the cache prototype belongs in nginx and other caches; libcurl is useful for a second implementation of Retry-After-Ms and for client examples. `CURLINFO_RETRY_AFTER` currently returns seconds and should retain those units; a millisecond result needs a distinct API or an application-level adapter. [curl's cache inventory](https://everything.curl.dev/internals/caches.html) · [curl_easy_header](https://curl.se/libcurl/c/curl_easy_header.html) · [CURLINFO_RETRY_AFTER](https://curl.se/libcurl/c/CURLINFO_RETRY_AFTER.html)
