# Nix is the canonical build path; outputs remain in the store.
.DEFAULT_GOAL := preview
.PHONY: preview check reference-demo
preview:
	nix build .#draft
check:
	nix flake check
reference-demo:
	nix run .#reference-demo
