# Workspace layout

Maintainer guidance for the surrounding local workspace. A public clone does not need this layout.

The local `http_rfc/` workspace holds this Internet-Draft repository alongside
prototype implementations, research, and experiments. Several directories are
separate Git repositories; preserve their histories and repository boundaries.
Only this guide and the draft repository's contents are versioned here.

This page is the authoritative description of the layout and the filing
conventions. The workspace `README.md` points here and adds only local
commands.

Start with the [draft README](../README.md) or the [one-page summary](one-pager.md).
Published measurements and retained result summaries live in this repository.
The surrounding workspace's current notes are in its own `docs/handoff.md`, which is outside this repository.

## Structure

The workspace has had this layout since 5 December 2026. Paths in this guide
are relative to the surrounding workspace, unless stated otherwise.

```text
http_rfc/
├── README.md                         # Workspace entry point linking to this guide
├── draft-seddon-httpbis-subsecond-freshness/
│                                     # This repository, including published results
├── implementations/
│   ├── nginx/                        # nginx fork
│   ├── nginx-tests/                  # nginx integration-test repository
│   ├── trafficserver/                # Traffic Server fork
│   └── curl-prototype/               # Standalone curl prototype
├── docs/
│   ├── plans/                        # Implementation designs and plans
│   ├── reviews/                      # PR, RFC, security, and red-team reviews
│   ├── analysis/                     # Workspace analysis reports
│   ├── correspondence/               # Email drafts and PR descriptions
│   ├── handoff.md                    # Current state and next steps
│   └── archive/                      # Handoff history and superseded notes
├── research/
│   ├── sources/                      # Reference documents and source notes
│   └── survey-2026-11-27/            # Survey checkouts at recorded revisions
├── runs/                             # Retained raw experiments, grouped by run
├── worktrees/
│   └── nginx/                        # Registered nginx worktrees
├── nix/                              # Workspace build recipes
└── scratch/                          # Disposable builds and temporary output
```

Before that date the repositories, worktrees (`wt/`), dated benchmark and survey
directories, working documents, build outputs, and logs all sat at the workspace
root. The workspace's `docs/archive/` has a table of old and new names.

Of the nginx worktrees, `millisecond` (branch
`http-cache-millisecond-freshness`), `jitter` (branch `cache-fine-jitter`) and
`fine-age-clocks` (branch `fine-age-clocks`, the latest) hold the prototype. The others, and the branch checked out in `implementations/nginx/`,
are unrelated nginx work.

## Filing conventions

- Keep each raw experiment in `runs/<experiment>-<YYYY-MM-DD>/`, with its logs,
  load records, configuration, revision identifiers, and run instructions.
- Keep published summaries in this repository's `results/`. Where a summary is in
  `results/<name>/`, its raw run is `runs/<name>/`; the two summaries of
  27 November share `runs/benchmarks-2026-11-27/`. `runs/README.md` lists every
  run with its summary. Retain evidence needed to reproduce claims.
- Keep working documents (`docs/`), `research/sources/`, raw output, generated
  configurations and local paths out of every repository.
- Keep implementation tests and benchmark scripts with their implementation,
  including the existing `contrib/subsecond-cache` directories.
- Put rebuildable binaries, build trees, and temporary mutation output in
  `scratch/`, which can be deleted at any time. Retain useful mutation reports
  and reproduction details in `runs/`.
- Give each document one authoritative home. Use lowercase, hyphenated names for
  new workspace documents, and archive superseded notes explicitly.
- Keep the handoff short and current; put historical entries in `docs/archive/`.
- When moving a repository or worktree, update links and scripts, use Git worktree
  move/repair commands, and rebuild outputs with embedded paths. Check absolute
  paths in Nix recipes.
