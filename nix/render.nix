{
  pkgs,
  src,
  # Empty for the committed "-latest" render; two digits for a numbered one.
  rev ? "",
}:
let
  stem = "draft-seddon-httpbis-subsecond-freshness";
  # The version is the document date, so the two cannot disagree.
  dateLine = builtins.match ".*\ndate: ([0-9]{4}-[0-9]{2}-[0-9]{2})\n.*" (
    builtins.readFile (src + "/${stem}.md")
  );
in
assert pkgs.lib.assertMsg (dateLine != null) "${stem}.md needs a 'date: YYYY-MM-DD' line";
pkgs.stdenvNoCC.mkDerivation {
  pname = "subsecond-freshness-draft${pkgs.lib.optionalString (rev != "") "-${rev}"}";
  version = builtins.head dateLine;
  src = pkgs.lib.fileset.toSource {
    root = src;
    fileset = pkgs.lib.fileset.unions [
      (src + "/${stem}.md")
      ./references
      ./scripts/render.sh
      ./scripts/check.py
    ];
  };
  nativeBuildInputs = [
    pkgs.rubyPackages.kramdown-rfc2629
    pkgs.xml2rfc
    pkgs.python3
  ];
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    bash nix/scripts/render.sh "$out" ${rev}
    runHook postBuild
  '';
  dontInstall = true;
  dontFixup = true;
}
