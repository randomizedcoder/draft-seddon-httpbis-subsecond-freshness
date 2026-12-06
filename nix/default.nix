{ pkgs, src, revision }:
let
  draft = import ./render.nix { inherit pkgs src; };
  site = import ./site.nix { inherit pkgs src draft revision; };
in {
  packages = { inherit draft site; default = draft; };
  checks = import ./checks.nix { inherit pkgs src draft site; };
  devShells.default = import ./shell.nix { inherit pkgs; };
  apps.reference-demo = {
    type = "app";
    program = "${pkgs.writeShellApplication {
      name = "reference-demo";
      runtimeInputs = [ pkgs.nix pkgs.python3 pkgs.git pkgs.wrk ];
      text = ''exec python3 ${./scripts/reference-demo.py} "$@"'';
    }}/bin/reference-demo";
  };
}
