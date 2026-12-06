# The landing page and the rendered draft, as served from rendered/.
{ pkgs, draft }:
pkgs.runCommand "subsecond-freshness-site" { } ''
  mkdir -p "$out"
  cp ${draft}/* "$out/"
  cp ${./index.html} "$out/index.html"
''
