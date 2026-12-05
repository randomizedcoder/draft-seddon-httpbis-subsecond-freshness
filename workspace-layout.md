# Workspace layout

The local `http_rfc/` workspace holds this Internet-Draft repository alongside
prototype implementations, research, and experiments. Several directories are
separate Git repositories; preserve their histories and repository boundaries.
Only this guide and the draft repository's contents are versioned here.

Start with the [draft README](README.md) or the [one-page summary](one-pager.md).
Published measurements and retained result summaries live in this repository.
The surrounding workspace's current notes are in `http_rfc/HANDOFF.md`.

## Target structure

The tree below is the target layout. The folders have not yet been moved;
the current locations are listed underneath it. Paths in this guide are relative
to the surrounding workspace, unless stated otherwise.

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

Currently, `nginx/`, `nginx-tests/`, `trafficserver/`, and `curl-prototype/` are at
the workspace root. Worktrees are in `wt/`; dated benchmark and survey directories,
working documents, build outputs, and logs also sit at the root.

## Filing conventions

- Keep each raw experiment in `runs/<experiment>-<YYYY-MM-DD>/`, with its logs,
  load records, configuration, revision identifiers, and run instructions.
- Keep published summaries in this repository's `results/`; record the
  corresponding raw run location. Retain evidence needed to reproduce claims.
- Keep implementation tests and benchmark scripts with their implementation,
  including the existing `contrib/subsecond-cache` directories.
- Put rebuildable binaries, build trees, and temporary mutation output in
  `scratch/`. Retain useful mutation reports and reproduction details in `runs/`.
- Give each document one authoritative home. Use lowercase, hyphenated names for
  new workspace documents, and archive superseded notes explicitly.
- Keep the handoff short and current; put historical entries in `docs/archive/`.
- When migrating, update links and scripts, use Git worktree move/repair commands,
  and rebuild outputs with embedded paths. Check absolute paths in Nix recipes.
