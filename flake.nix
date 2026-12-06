# Thin orchestrator; per-system outputs are assembled in ./nix/default.nix.
{
  description = "Reproducible renders of Millisecond Resolution for HTTP Durations";
  inputs.nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      perSystem = system: import ./nix { pkgs = nixpkgs.legacyPackages.${system}; src = ./.; revision = self.rev or self.dirtyRev or "working-copy"; };
      each = f: nixpkgs.lib.genAttrs systems (system: f (perSystem system));
    in {
      packages = each (p: p.packages);
      checks = each (p: p.checks);
      devShells = each (p: p.devShells);
      apps = each (p: p.apps);
    };
}
