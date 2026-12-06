# Prototype development history

Historical observations moved from the draft. The [current status tables](prototype.md#prototype-conformance) identify supported behaviour and limits. References such as `[draft section](../draft-seddon-httpbis-subsecond-freshness.md#fine-age)` below name anchors in the [draft source](../draft-seddon-httpbis-subsecond-freshness.md).

The author's nginx prototype made each mistake below. All of them passed
its tests, which ran on an idle machine over loopback. They are listed so
that other implementers do not repeat them.

| Mistake in the prototype | Effect | How to avoid it |
|--------------------------|--------|-----------------|
| Age came from a clock value that the server reads once per event-loop pass, or once per configured interval, and reuses | Age-Ms was printed to the millisecond but could be late by the whole interval. An entry could be reused after its deadline | Read the clock for each fine decision, or add the longest interval between readings to the age ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#fine-age)) |
| Request delay came from the same reused value | The delay could read as zero, which understated the age | Take both ends of the delay from readings that can only make it longer ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#fine-age)) |
| A negative age was clamped to zero | A clock that stepped back produced a response that looked new | Treat a negative age as a clock fault: stop using the fine age and report none ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#fine-age)) |
| The guard against clock steps compared the wall clock with a monotonic clock, and compiled to nothing where no monotonic clock existed | The guard was always satisfied on such builds | Refuse to enable fine age where elapsed time cannot be checked ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#fine-age)) |
| Millisecond deadlines were kept in fields sized for seconds | Fine handling silently did nothing where the field was 32 bits wide | Check the width at configuration time and fail loudly ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#delta-ms)) |
| Age-Ms was sent to every client once fine age was enabled | Fine timing reached recipients that had no use for it ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-privacy)) | Make generation a separate setting, off by default ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#generate)) |
| An Age-Ms value too large to give a deadline made the response uncacheable | A bad value from upstream removed caching altogether | Ignore the fine value and apply the base ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-values)) |
| A stored entry without fine age was served with the Age it arrived with | The time spent in this cache was missing from Age | Generate Age as [RFC 9111](https://www.rfc-editor.org/rfc/rfc9111.html) requires on every path, including fallback ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#generate)) |
| Nothing recorded why a fine age was not used | An operator could not tell a working path from one that had fallen back to whole seconds | Log or expose the reason for each fallback ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-checklist)) |

Three points apply to testing.

- Check that each test fails without its fix. The prototype's fixes were
  written before most of their tests, so its test harness puts each
  mistake back, one at a time, and requires a test to fail. All nine are
  caught, as are the four later corrections below. The two build-time checks are exercised through a helper and an
  edited build, not on a platform that lacks the feature.

- A test on an idle machine does not show the first two mistakes, because
  the clock is read often. Run the tests with the coarsest clock setting
  the implementation allows, and check that no entry is reused past its
  deadline and that no reported age is less than the elapsed time.
- Assert the values of Age and Age-Ms, and the absence of Age-Ms where it
  is not enabled. The prototype's integration tests first checked only
  the cache status of each response.

A later review found further problems. Each is an interaction between
parts that are correct alone, which tests of single fixes do not show.

| Problem in the prototype | Effect | How to avoid it | Prototype now |
|--------------------------|--------|-----------------|---------------|
| After a restart or a clock step, every fine entry is refused at once | All such entries are fetched again together ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-clocks)) | Record enough to keep the age across a restart, or spread the refetches | Corrected for a restart of the server: the stored response records the difference between the two clocks. After a clock step, a suspend or a reboot the entry is still refused; it is then validated, and a 304 keeps it |
| A request waiting for another's fetch of the same response looked again only every 500 milliseconds | With a lifetime of 200 milliseconds, the response was stale again before the waiting request saw it | Wake waiting requests when the fetch completes ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-load)) | Corrected within one worker process: waiting requests are woken when the fetch ends. A request waiting in another process looks again after 5 milliseconds, then at doubling intervals |
| A response with a lifetime shorter than its fetch was stale when it arrived | The requests that waited for it could not use it, and each fetched in turn | Give the response a lifetime longer than the fetch, or a stale window ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-load)) | Not a defect: Section 4 of RFC9111 allows a response to serve collapsed requests only where the cache may reuse it for them. With a stale window, the woken requests are all served the response while one refreshes it |
| An entry validated with a 304 was discarded and fetched in full by the next request | Each validation cost two upstream requests | Update the stored metadata in place ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#validation)) | Corrected where the stored fields keep their length, as one write; otherwise the entry is still discarded |
| A 304 generated from a stored response carried no Age or Age-Ms | The recipient took the response as new. With a base of two seconds and a companion of 2000 milliseconds, a cache behind another reused a response until it was 4.5 seconds old | Send the age on a 304, and do not let a 304 without one lower a stored age ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#generate), [draft section](../draft-seddon-httpbis-subsecond-freshness.md#validation)) | Corrected in both prototypes, on their `cache-fine-jitter` branches |
| Each fallback wrote a log line | A busy path with a bad companion filled the log | Limit the rate of the log, and keep a per-response indication | Corrected: one line a second for each reason |
| Two configurations shared one store, one with fine age and one without | Each replaced the other's stored format, so shared responses were fetched repeatedly | Do not share a store across the two, or use one stored format | A warning when the configuration is checked |
| Turning fine age off left every response stored with it unreadable | The whole store was fetched again | Let the whole-second code read the fine format, never past the fine deadline | Corrected: such a response is used in whole seconds and can expire up to a second early |
| Age-Ms was enabled for a whole configuration block | Every recipient of that block received it, user agents included ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-privacy)) | Choose the recipients for each request ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#generate)) | Corrected: the setting can be a per-request value, so that only named downstream caches receive the field |
| A clock that the unit tests could fix was compiled into the server | Test code was present in the path that decides freshness | Keep test hooks out of the built server | Corrected: the hook exists only in the test build |

Applying request directives is a further point. The server ignored them
before; the prototype's option to apply them lets any client force an
upstream request ([draft section](../draft-seddon-httpbis-subsecond-freshness.md#sec-load)). The option is off by default.
