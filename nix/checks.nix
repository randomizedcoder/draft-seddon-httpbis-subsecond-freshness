{
  pkgs,
  src,
  draft,
  site,
}:
let
  nixFiles = pkgs.lib.fileset.toSource {
    root = src;
    fileset = pkgs.lib.fileset.fileFilter (file: file.hasExt "nix") src;
  };
in
{
  render = draft;
  # The committed render must be what the source builds to.
  rendered = pkgs.runCommand "check-committed-render" { } ''
    if ! diff -r ${site} ${src + "/rendered"} > /dev/null; then
      echo "rendered/ is out of date: run 'nix run .#render' and commit the result" >&2
      exit 1
    fi
    touch "$out"
  '';
  site = pkgs.runCommand "check-draft-site" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    python3 ${./scripts/check.py} --site ${site}
    touch "$out"
  '';
  # Links can point anywhere in the repository, so this reads all of it.
  repository = pkgs.runCommand "check-draft-repository" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    python3 ${./scripts/check.py} ${src}
    touch "$out"
  '';
  format = pkgs.runCommand "check-nix-format" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
    nixfmt --check $(find ${nixFiles} -name '*.nix')
    touch "$out"
  '';
}
