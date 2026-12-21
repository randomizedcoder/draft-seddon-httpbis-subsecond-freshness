# Millisecond Resolution for HTTP Durations

<a id="executive-summary"></a>
<a id="summary"></a>

An individual discussion proposal for the HTTP Working Group: express a
200 ms cache lifetime and carry fractional age between configured caches,
while retaining a sender-chosen whole-second fallback. It is an
individual Internet-Draft,
[draft-seddon-httpbis-subsecond-freshness](https://datatracker.ietf.org/doc/draft-seddon-httpbis-subsecond-freshness/),
not an adopted WG document.

**[Read the rendered draft](https://randomizedcoder.github.io/draft-seddon-httpbis-subsecond-freshness/rendered/draft-seddon-httpbis-subsecond-freshness.html)** ·
**[Two-minute summary](docs/one-pager.md)** · **[Try the demo](nix/README.md#reference-demo)**

The same render is committed as [plain text](rendered/draft-seddon-httpbis-subsecond-freshness.txt), with the HTML and XML beside it in `rendered/`.

```http
Cache-Control: max-age=0, max-age-ms=200
Age: 0
Age-Ms: 175
```

A receiving cache on a configured supporting path has at most 25 ms left
before accounting for request delay and local residence. Other caches
apply `max-age=0`. The full path, including failover, must maintain fine age.

<a id="contents"></a>

## Find your way

| Goal | Start here |
|---|---|
| Review the wire rules | [Draft source](draft-seddon-httpbis-subsecond-freshness.md) |
| Understand the design and limitations | [Documentation guide](docs/README.md) |
| Inspect experiments and their provenance | [Results guide](results/README.md) |
| Inspect the implementation survey | [Survey notes](survey/survey-notes.md) |
| Build HTML and text | [Reproducible Nix build](nix/README.md) |
| Search reference documents locally | [Reference copies](rfcs/README.md) |

<a id="building-the-draft"></a>

## Build

```sh
nix build           # result/ contains XML, HTML and text
nix flake check     # rendering, local links and result formats
nix develop        # the same rendering tools for editing
```

The committed lock file pins the tools; bibliography snapshots and the
explicit document date keep rendering independent of moving references
and today's date. Generated files remain untracked.

## Prototypes

There are two prototypes: a fork of nginx and a fork of Apache Traffic Server. All the changes are on one branch in each repository.

| Repository | Branch | Contents |
|---|---|---|
| [randomizedcoder/nginx](https://github.com/randomizedcoder/nginx/tree/http-cache-millisecond-freshness) | `http-cache-millisecond-freshness` | The cache changes, in `src/http` |
| [randomizedcoder/nginx, `contrib/subsecond-cache`](https://github.com/randomizedcoder/nginx/tree/http-cache-millisecond-freshness/contrib/subsecond-cache) | `http-cache-millisecond-freshness` | How to build and run it, unit tests, known problems and the benchmark scripts |
| [randomizedcoder/nginx-tests](https://github.com/randomizedcoder/nginx-tests/tree/http-cache-millisecond-freshness) | `http-cache-millisecond-freshness` | Integration tests, in the `proxy_cache_fine*.t` files |
| [randomizedcoder/trafficserver](https://github.com/randomizedcoder/trafficserver/tree/http-cache-millisecond-freshness) | `http-cache-millisecond-freshness` | The cache changes, in `src/proxy/http`, and the `stale_response` plugin change |
| [randomizedcoder/trafficserver, `contrib/subsecond-cache`](https://github.com/randomizedcoder/trafficserver/tree/http-cache-millisecond-freshness/contrib/subsecond-cache) | `http-cache-millisecond-freshness` | Settings, how to run the tests, integration tests and the benchmark scripts |

To see only the prototypes' changes: [nginx compare](https://github.com/randomizedcoder/nginx/compare/master...http-cache-millisecond-freshness) · [nginx-tests compare](https://github.com/randomizedcoder/nginx-tests/compare/master...http-cache-millisecond-freshness) · [trafficserver compare](https://github.com/randomizedcoder/trafficserver/compare/master...http-cache-millisecond-freshness)

Each branch also has a pull request against its own fork's `master`, for reading and commenting on the diff. They are not for merging and are not proposed to the upstream projects: [nginx #13](https://github.com/randomizedcoder/nginx/pull/13) · [nginx-tests #1](https://github.com/randomizedcoder/nginx-tests/pull/1) · [trafficserver #1](https://github.com/randomizedcoder/trafficserver/pull/1)

Lifetime jitter and the age on a 304 were developed on a branch, `cache-fine-jitter`, in each repository, and merged into the branch above on 9 December 2026: [nginx #14](https://github.com/randomizedcoder/nginx/pull/14) · [nginx-tests #2](https://github.com/randomizedcoder/nginx-tests/pull/2) · [trafficserver #2](https://github.com/randomizedcoder/trafficserver/pull/2)

Tests that a fine age does not use `Date` and that each tier counts the delays above it are on a branch, `fine-age-clocks`, in each repository, with a pull request against the branch above: [nginx #15](https://github.com/randomizedcoder/nginx/pull/15) · [nginx-tests #3](https://github.com/randomizedcoder/nginx-tests/pull/3) · [trafficserver #3](https://github.com/randomizedcoder/trafficserver/pull/3)

## Contributing

Discuss the proposal on `ietf-http-wg@w3.org`, or open an issue or pull request.
See [CONTRIBUTING.md](CONTRIBUTING.md) for the IETF contribution terms and
[LICENSE](LICENSE) for the code licence.

Maintainers of the surrounding local workspace should also read
[workspace layout](docs/workspace-layout.md); a normal clone needs none of
those neighbouring directories.
