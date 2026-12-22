{
  pkgs,
  src,
  draft,
  site,
  idnits,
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
  # The local stand-in for the datatracker's idnits3 checks.
  nits = pkgs.runCommand "check-xml-nits" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    cp ${./scripts/check.py} check.py
    cp ${./scripts/test_check.py} test_check.py
    python3 test_check.py
    python3 check.py --nits ${draft}/draft-seddon-httpbis-subsecond-freshness.xml
    touch "$out"
  '';
  # idnits3 offline, so it runs in the sandbox; comments (the BCP 14
  # non-breaking space) are allowed, warnings and errors are not. idnits
  # needs a numbered name; offline it checks only the form, so the
  # placeholder revision 99 stands in for the next one.
  idnits =
    let
      numbered = import ./render.nix {
        inherit pkgs src;
        rev = "99";
      };
    in
    pkgs.runCommand "check-idnits" { nativeBuildInputs = [ idnits ]; } ''
      export HOME=$TMPDIR
      idnits --offline --mode submission --no-progress --no-color --fail-on warnings \
        ${numbered}/draft-seddon-httpbis-subsecond-freshness-99.xml
      touch "$out"
    '';
  format = pkgs.runCommand "check-nix-format" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
    nixfmt --check $(find ${nixFiles} -name '*.nix')
    touch "$out"
  '';
}
