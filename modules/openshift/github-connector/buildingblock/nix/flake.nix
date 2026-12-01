{
  description = "Python with the packages dispatch_github_workflow.py imports";

  inputs.nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-25.11";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
    in
    {
      packages = nixpkgs.lib.genAttrs systems (system: {
        python = nixpkgs.legacyPackages.${system}.python3.withPackages (ps: [ ps.cryptography ]);
      });
    };
}
