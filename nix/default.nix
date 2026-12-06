{ pkgs, src }:
let
  draft = import ./render.nix { inherit pkgs src; };
  site = import ./site.nix { inherit pkgs draft; };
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
  # Copies the built site into rendered/, the copy that is committed and
  # that GitHub Pages serves.
  render = pkgs.writeShellApplication {
    name = "render";
    text = ''
      if [ ! -f flake.nix ] || [ ! -d rendered ]; then
        echo "Run from the repository root" >&2
        exit 2
      fi
      install -m 644 ${site}/* rendered/
      echo "rendered/ now matches the draft source; review and commit it"
    '';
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
  apps.render = {
    type = "app";
    program = pkgs.lib.getExe render;
    meta.description = "Write the rendered draft and landing page into rendered/ for committing";
  };
  apps.reference-demo = {
    type = "app";
    program = pkgs.lib.getExe referenceDemo;
    meta.description = "Run the pinned five-cache nginx illustration";
  };
  # nixfmt wrapped so that a bare "nix fmt" formats the whole tree.
  formatter = pkgs.nixfmt-tree;
}
