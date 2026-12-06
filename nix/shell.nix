{ pkgs }:
pkgs.mkShell {
  packages = [ pkgs.rubyPackages.kramdown-rfc2629 pkgs.xml2rfc pkgs.python3 pkgs.gnumake ];
}
