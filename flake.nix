{
  description = "Flake for meshstack-hub";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-25.11";
    unstable.url = "github:nixos/nixpkgs?ref=nixpkgs-unstable";
  };

  outputs = { self, nixpkgs, unstable }:

  let
    # These tools are pre-installed in github actions, so we can save the time for installing them.
    github_actions_preinstalled = pkgs:
      with pkgs;
      [
        awscli2
        (azure-cli.withExtensions [ azure-cli.extensions.account ])
      ];

    # core packages required in CI and not preinstalled in github actions
    core_packages = pkgs: unstable_pkgs:
      with pkgs;
      [
        git
        nodejs
        unstable_pkgs.opentofu
        tflint
        tfupdate
        terragrunt
        terraform-docs
        jq
        pre-commit
        pngquant
        go-task
        # run by `task lint`
        shellcheck
        actionlint
        unstable_pkgs.zizmor
        unstable_pkgs.ruff
        unstable_pkgs.ty
        # the github-connector scripts import cryptography, and ty resolves it from here
        (python3.withPackages (ps: [ ps.cryptography ]))
      ];

    dev_packages = pkgs:
      with pkgs;
      [
        # Go toolchain for tools/ development
        go
        golangci-lint

        # cloud shells and secret management
        pkgs.vault-bin
        (pkgs.google-cloud-sdk.withExtraComponents [ pkgs.google-cloud-sdk.components.gke-gcloud-auth-plugin ])
        pkgs.kubectl
      ];

    defaultShellForSystem = system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getName pkg) [
            "vault-bin"
          ];
        };
        unstable_pkgs = import unstable { inherit system; };
      in {
        default = pkgs.mkShellNoCC {
          name = "meshstack-hub";
          packages = (github_actions_preinstalled pkgs) ++ (core_packages pkgs unstable_pkgs) ++ (dev_packages pkgs);
        };

        website = pkgs.mkShell {
          name = "Website Development Shell";
          packages = (core_packages pkgs unstable_pkgs) ++ (dev_packages pkgs) ++ [
            pkgs.nodejs_20
            pkgs.yarn
          ];
          shellHook = ''
            if [ ! -d node_modules ]; then
              npm install -g npm@latest
            fi
            npm install gray-matter
          '';
        };
      };

  in {
    devShells = {
      aarch64-darwin = defaultShellForSystem "aarch64-darwin";
      x86_64-darwin = defaultShellForSystem "x86_64-darwin";
      x86_64-linux = defaultShellForSystem "x86_64-linux" // {
        github_actions =
          let
            pkgs = import nixpkgs { system = "x86_64-linux"; };
            unstable_pkgs = import unstable { system = "x86_64-linux"; };
          in
          pkgs.mkShellNoCC {
            name = "meshstack-hub-ghactions";
            packages = (core_packages pkgs unstable_pkgs);
          };
      };
    };
  };
}
