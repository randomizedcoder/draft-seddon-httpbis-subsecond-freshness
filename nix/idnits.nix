# idnits3, the checker the datatracker runs on upload, pinned to the
# version it reported for -00 so that a local run matches the upload.
{ pkgs }:
pkgs.buildNpmPackage rec {
  pname = "idnits";
  version = "3.3.0";
  src = pkgs.fetchFromGitHub {
    owner = "ietf-tools";
    repo = "idnits";
    tag = version;
    hash = "sha256-dLPlO7I/VDaGsKtHEARcKT/Xi679voMdRI+xIxLHYvE=";
  };
  npmDepsHash = "sha256-wUA3OBJL0cKGgxCx0XuK/kDLLc8IkW4Lo6sWi/eBgeQ=";
  # Plain JavaScript modules: nothing to compile.
  dontNpmBuild = true;
  meta = {
    description = "Inspect Internet-Draft documents for IETF conformance";
    homepage = "https://github.com/ietf-tools/idnits";
    license = pkgs.lib.licenses.bsd3;
    mainProgram = "idnits";
  };
}
