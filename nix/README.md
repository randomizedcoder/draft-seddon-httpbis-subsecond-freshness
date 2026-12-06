# Reproducible rendering

Run from the public repository root:

```sh
nix build                 # XML, HTML and text under result/
nix build .#site          # Pages landing page and draft downloads
nix flake check           # Render plus links, bibliography and result formats
nix develop               # Same tools for editing
nix fmt                   # Format the Nix files
```

The root flake only wires systems and outputs. `default.nix` assembles the rendering, site, checks and development shell. The shell takes its tools from the render, so the two cannot differ. `nix flake check` also checks that the Nix files are formatted. Supported systems are x86_64 Linux, aarch64 Linux and Apple Silicon. Linux is the CI build platform; the other systems require their own build verification.

`flake.lock` pins Nixpkgs, including kramdown-rfc and xml2rfc. The document date is explicit in the Markdown front matter. Both renderers run without network reference resolution; the build checks the bibliography manifest before rendering. A missing snapshot is an error. The installed tools and declared inputs must first be available from the Nix store or fetched by Nix.

No existing `lib/`, `.refcache`, host tool installation or adjacent implementation checkout is required. Generated outputs stay untracked. A Git-backed flake sees only files known to Git: `git add` a new file before building, or use `nix build path:.#draft`, which reads the directory as it is.

## Updating pins and references

Update Nixpkgs deliberately with `nix flake update nixpkgs`, review the lock diff, and run the checks. Do not update pins during ordinary builds.

Bibliography snapshots live in `references/`; `manifest.json` records source URLs and SHA-256 hashes. They were seeded from the existing reference cache, preserving the previously rendered citations. The MoQ snapshot is draft-ietf-moq-transport-23 and HLS is draft-pantos-hls-rfc8216bis-22; their stable citation identifiers are unchanged.

To update a reference, fetch its XML from the manifest's source into a temporary file outside the repository. For a moving draft, select an explicit revision first. Review title, authors, date, target and seriesInfo; preserve its citation anchor. Replace only that snapshot and its manifest hash/source URL. Render and inspect the citation before accepting the change. A source change adding a citation must add its snapshot and manifest entry together. Change the document date intentionally when revising the draft; rendering does not advance it.

## Pages and CI

PRs and main pushes build downloadable previews with the same flake commands. Deployment is disabled until a maintainer selects GitHub Actions as the Pages source and sets the repository variable `PAGES_ENABLED` to `true`. The prepared workflow deploys only successful main pushes and grants Pages/OIDC permissions only to the deployment job. It does not submit drafts to the IETF or create releases.

The landing page records the source commit, with `-dirty` appended when the tree has uncommitted changes. Pages upload/deploy actions are pinned to [upload v3.0.1](https://github.com/actions/upload-pages-artifact/commit/56afc609e74202658d3ffba0e8f6dda462b719fa) and [deploy v4.0.5](https://github.com/actions/deploy-pages/commit/d6db90164ac5ed86f2b6aed7e0febac5b3c0c03e).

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
