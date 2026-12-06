{
  pkgs,
  draft,
  revision,
}:
pkgs.runCommand "subsecond-freshness-site" { } ''
  mkdir -p "$out"
  cp ${draft}/* "$out/"
  substitute ${./index.html} "$out/index.html" \
    --replace-fail @REVISION@ ${pkgs.lib.escapeShellArg revision}
''
