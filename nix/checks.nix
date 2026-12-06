{ pkgs, src, draft, site }:
{
  render = draft;
  site = pkgs.runCommand "check-draft-site" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    python3 ${./scripts/check.py} --site ${site}
    touch "$out"
  '';
  repository = pkgs.runCommand "check-draft-repository" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    python3 ${./scripts/check.py} ${src}
    touch "$out"
  '';
}
