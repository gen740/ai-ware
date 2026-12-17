{
  description = "A stateless native macOS Markdown and live PDF viewer";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "aarch64-darwin" "x86_64-darwin" ];
      forDarwin = nixpkgs.lib.genAttrs systems;
    in {
      packages = forDarwin (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          docpeek = pkgs.callPackage ./packaging/mdview.nix { };
        in {
          inherit docpeek;
          default = docpeek;
        });
      apps = forDarwin (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.default}/bin/docpeek";
        };
      });
    };
}
