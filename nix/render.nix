{ pkgs, src }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "subsecond-freshness-draft";
  version = "2026-12-06";
  src = pkgs.lib.fileset.toSource {
    root = src;
    fileset = pkgs.lib.fileset.unions [
      (src + "/draft-seddon-httpbis-subsecond-freshness.md")
      ./references ./scripts/render.sh ./scripts/check.py
    ];
  };
  nativeBuildInputs = [ pkgs.rubyPackages.kramdown-rfc2629 pkgs.xml2rfc pkgs.python3 ];
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    bash nix/scripts/render.sh "$out"
    runHook postBuild
  '';
  dontInstall = true;
  dontFixup = true;
}
