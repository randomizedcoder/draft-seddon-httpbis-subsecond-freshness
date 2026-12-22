# Reproducible rendering

Run from the public repository root:

```sh
nix build                 # XML, HTML and text under result/
nix run .#render          # Refresh the committed copy in rendered/
nix build .#site          # The same files under result/, without touching rendered/
nix flake check           # Render plus links, bibliography, result formats and idnits3
nix run .#submission -- 01   # versioned/draft-...-01.{xml,txt,html}, checked by idnits3
nix run .#idnits -- FILE     # idnits3 3.3.0, the version the datatracker ran on -00
nix develop               # Same tools for editing
nix fmt                   # Format the Nix files
```

The root flake only wires systems and outputs. `default.nix` assembles the rendering, site, checks and development shell. The shell takes its tools from the render, so the two cannot differ. `nix flake check` also checks that the Nix files are formatted. Supported systems are x86_64 Linux, aarch64 Linux and Apple Silicon. Only x86_64 Linux has been built; the other systems require their own build verification.

`flake.lock` pins Nixpkgs, including kramdown-rfc and xml2rfc. The document date is explicit in the Markdown front matter. Both renderers run without network reference resolution; the build checks the bibliography manifest before rendering. A missing snapshot is an error. The installed tools and declared inputs must first be available from the Nix store or fetched by Nix.

No existing `lib/`, `.refcache`, host tool installation or adjacent implementation checkout is required. The render and its landing page are committed in `rendered/` so that they can be read without building. After changing the draft source, run `nix run .#render` and commit the result with the change; `nix flake check` fails when `rendered/` differs from what the source builds to. A Git-backed flake sees only files known to Git: `git add` a new file before building, or use `nix build path:.#draft`, which reads the directory as it is.

## Updating pins and references

Update Nixpkgs deliberately with `nix flake update nixpkgs`, review the lock diff, and run the checks. Do not update pins during ordinary builds.

Bibliography snapshots live in `references/`; `manifest.json` records source URLs and SHA-256 hashes. They were seeded from the existing reference cache, preserving the previously rendered citations. The MoQ snapshot is draft-ietf-moq-transport-23 and HLS is draft-pantos-hls-rfc8216bis-22; their stable citation identifiers are unchanged.

To update a reference, fetch its XML from the manifest's source into a temporary file outside the repository. For a moving draft, select an explicit revision first. Review title, authors, date, target and seriesInfo; preserve its citation anchor. Replace only that snapshot and its manifest hash/source URL. Render and inspect the citation before accepting the change. A source change adding a citation must add its snapshot and manifest entry together. Change the document date intentionally when revising the draft; rendering does not advance it.

## Publishing

There is no CI. Everything runs locally with the commands above.

GitHub Pages serves the `main` branch as it is, so the committed `rendered/` directory is the published site: the draft is at `rendered/draft-seddon-httpbis-subsecond-freshness.html`. The empty `.nojekyll` file at the repository root tells Pages to serve the files unchanged.

Before merging a change to the draft source:

```sh
nix run .#render
nix flake check
```

Commit `rendered/` with the source change. Nothing here submits drafts to the IETF or creates releases.

## Submitting a revision

kramdown-rfc still writes some RFC 7991 v2 elements (`spanx`, `list`, `texttable`), which idnits3 reports as deprecated. The render converts them with `xml2rfc --v2v3`, drops the empty `organization` element kramdown-rfc writes for an author without one, empties table cells that hold only a non-breaking space, and replaces tabs from bibxml abstracts with spaces.

`idnits.nix` packages idnits3 from the `ietf-tools/idnits` tag 3.3.0, the version the datatracker reported for -00. `nix flake check` runs it offline in submission mode on a copy named as placeholder revision 99, and fails on any warning or error; the one comment left is BCP 14's non-breaking space. `check.py --nits` is a stricter local check (no non-ASCII beyond that space), with table-driven tests in `scripts/test_check.py`. Online lookups, such as downrefs, need the network, so only the submission app runs them.

To build a revision, tag the previous one, set `date:` to the upload day, then run `nix run .#submission -- NN`; it runs idnits3 online and stops on a warning. Upload `versioned/draft-seddon-httpbis-subsecond-freshness-NN.xml` at <https://datatracker.ietf.org/submit/>; the datatracker runs idnits3 again and shows its report before posting.

## Reference demo

```sh
nix run .#reference-demo -- --output ../runs/reference-demo-2026-12-06
python3 nix/scripts/reference-demo.py --verify ../runs/reference-demo-2026-12-06/published
```

Choose a new output directory outside the public repository. This builds clean nginx commit `ba93e9689fbd0e13648d14b4e9c2ae9bc539af7f` using its dependency lock, then runs its existing five-cache loopback harness: two-second warm-up, ten-second measurement, four connections, 100 ms fine lifetime against `max-age=1`. It requires Nix daemon access, fetch access for missing dependencies and local loopback listeners.

`raw/` retains logs and generated configurations locally. Only `published/` is suitable for review and publication: sanitized per-response ages, origin counts, recomputed summary and a provenance manifest. Verification recomputes the figures without Nix. The manifest contains source, dependency-lock and binary hashes, measurement settings, and host/load information without hostnames or local paths.

This is one illustrative run, not a statistical benchmark. The nginx whole-second baseline has known age-accounting limitations; it cannot isolate wire precision or establish a delivery-age bound. Historical benchmark results retain their original caveats. No new reference-demo measurement is claimed until a run succeeds and its bundle is reviewed.

## Verification of this change

On 6 December 2026, two clean temporary-tree renders with installed kramdown-rfc 1.7.29 and xml2rfc 3.35.0 produced byte-identical XML, HTML and text. Missing and altered bibliography snapshots were rejected. Local links, result JSON/CSV, Nix expression parsing and script syntax were checked.

Later the same day, on x86_64 Linux, `nix flake check` passed, `nix build .#draft --rebuild` reproduced the render bit for bit, and the outputs for aarch64 Linux and Apple Silicon evaluated. Builds on those two systems and the pinned reference-demo measurement remain unverified; no measurement bundle is published or claimed for the new demo yet.
