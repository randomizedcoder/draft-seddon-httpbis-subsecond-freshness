{ pkgs, src }:
let
  draft = import ./render.nix { inherit pkgs src; };
  idnits = import ./idnits.nix { inherit pkgs; };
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
  # Builds one numbered revision for upload to the datatracker, with the
  # same tools and checks as the render. Output goes to versioned/, which
  # git ignores.
  submission = pkgs.writeShellApplication {
    name = "submission";
    runtimeInputs = draft.nativeBuildInputs ++ [ idnits ];
    text = ''
      if [ ! -f flake.nix ] || [ ! -d rendered ] || [ $# -ne 1 ]; then
        echo "Usage, from the repository root: nix run .#submission -- REV  (such as 01)" >&2
        exit 2
      fi
      bash nix/scripts/render.sh versioned "$1"
      xml="versioned/draft-seddon-httpbis-subsecond-freshness-$1.xml"
      # Online, as on upload: lookups such as downrefs need the network.
      idnits --mode submission --no-progress --fail-on warnings "$xml"
      ls -l "versioned/draft-seddon-httpbis-subsecond-freshness-$1".*
    '';
  };
in
{
  packages = {
    inherit draft site idnits;
    default = draft;
  };
  checks = import ./checks.nix {
    inherit
      pkgs
      src
      draft
      site
      idnits
      ;
  };
  # The shell has exactly the tools the render uses, plus make.
  devShells.default = pkgs.mkShell {
    inputsFrom = [ draft ];
    packages = [
      pkgs.gnumake
      idnits
    ];
  };
  apps.render = {
    type = "app";
    program = pkgs.lib.getExe render;
    meta.description = "Write the rendered draft and landing page into rendered/ for committing";
  };
  apps.submission = {
    type = "app";
    program = pkgs.lib.getExe submission;
    meta.description = "Build draft-...-REV.{xml,txt,html} in versioned/ for the datatracker";
  };
  apps.idnits = {
    type = "app";
    program = pkgs.lib.getExe idnits;
    meta.description = "idnits3, the datatracker's checker, at the version it runs";
  };
  apps.reference-demo = {
    type = "app";
    program = pkgs.lib.getExe referenceDemo;
    meta.description = "Run the pinned five-cache nginx illustration";
  };
  # nixfmt wrapped so that a bare "nix fmt" formats the whole tree.
  formatter = pkgs.nixfmt-tree;
}
