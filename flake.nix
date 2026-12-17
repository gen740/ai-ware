{
  description = "Small native tools for working with AI agents";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { self, nixpkgs }:
    let
      darwin = nixpkgs.lib.genAttrs [ "aarch64-darwin" "x86_64-darwin" ];
    in {
      packages = darwin (system:
        let docpeek = nixpkgs.legacyPackages.${system}.callPackage ./tools/docpeek/packaging/mdview.nix { };
        in { inherit docpeek; default = docpeek; });

      apps = darwin (system:
        let docpeek = {
          type = "app";
          program = "${self.packages.${system}.docpeek}/bin/docpeek";
        };
        in { inherit docpeek; default = docpeek; });
    };
}
