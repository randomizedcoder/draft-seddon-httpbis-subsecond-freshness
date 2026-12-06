{
  pkgs,
  src,
  revision,
}:
let
  draft = import ./render.nix { inherit pkgs src; };
  site = import ./site.nix {
    inherit
      pkgs
      draft
      revision
      ;
  };
  referenceDemo = pkgs.writeShellApplication {
    name = "reference-demo";
    runtimeInputs = [
      pkgs.nix
      pkgs.python3
      pkgs.git
      pkgs.wrk
    ];
    text = ''exec python3 ${./scripts/reference-demo.py} "$@"'';
  };
in
{
  packages = {
    inherit draft site;
    default = draft;
  };
  checks = import ./checks.nix {
    inherit
      pkgs
      src
      draft
      site
      ;
  };
  # The shell has exactly the tools the render uses, plus make.
  devShells.default = pkgs.mkShell {
    inputsFrom = [ draft ];
    packages = [ pkgs.gnumake ];
  };
  apps.reference-demo = {
    type = "app";
    program = pkgs.lib.getExe referenceDemo;
    meta.description = "Run the pinned five-cache nginx illustration";
  };
  # nixfmt wrapped so that a bare "nix fmt" formats the whole tree.
  formatter = pkgs.nixfmt-tree;
}
