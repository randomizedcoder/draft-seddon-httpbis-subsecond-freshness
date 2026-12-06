# Nix is the canonical build path; outputs remain in the store.
.DEFAULT_GOAL := preview
.PHONY: preview render check reference-demo
preview:
	nix build .#draft
# Refresh the committed copy in rendered/.
render:
	nix run .#render
check:
	nix flake check
reference-demo:
	nix run .#reference-demo
