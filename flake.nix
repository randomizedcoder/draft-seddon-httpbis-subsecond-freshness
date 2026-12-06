# Thin orchestrator; per-system outputs are assembled in ./nix/default.nix.
{
  description = "Reproducible renders of Millisecond Resolution for HTTP Durations";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      perSystem =
        system:
        import ./nix {
          pkgs = nixpkgs.legacyPackages.${system};
          src = ./.;
          revision = self.rev or self.dirtyRev or "working-copy";
        };
      # One attribute set per output kind, each keyed by system.
      output = name: nixpkgs.lib.genAttrs systems (system: (perSystem system).${name});
    in
    nixpkgs.lib.genAttrs [
      "packages"
      "checks"
      "devShells"
      "apps"
      "formatter"
    ] output;
}
