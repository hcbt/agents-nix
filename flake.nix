{
  description = "Home Manager and devenv modules for CLI coding agents";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      treefmt-nix,
      git-hooks,
      ...
    }:
    let
      # The source the hooks and checks run against. `self.outPath` is the
      # flake's own tree.
      src = self.outPath;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      treefmtFor =
        pkgs:
        (treefmt-nix.lib.evalModule pkgs {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true;
          programs.prettier.enable = true;
        }).config.build;

      hooksFor =
        pkgs:
        git-hooks.lib.${pkgs.stdenv.hostPlatform.system}.run {
          inherit src;
          hooks = {
            treefmt = {
              enable = true;
              packageOverrides.treefmt = (treefmtFor pkgs).wrapper;
            };
            statix.enable = true;
            deadnix.enable = true;
            actionlint.enable = true;
            yamllint = {
              enable = true;
              settings.preset = "relaxed";
            };
            markdownlint-cli2 = {
              enable = true;
              excludes = [ "^tests/fixtures/" ];
              settings.configuration.config.MD013 = false;
            };
            typos.enable = true;
          };
        };
    in
    {
      homeManagerModules.default = import ./modules/home;
      devenvModules.default = import ./modules/devenv;
      lib = import ./lib { inherit (nixpkgs) lib; };

      formatter = forAllSystems (pkgs: (treefmtFor pkgs).wrapper);

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          # Installs the hooks below into .git/hooks on `nix develop`, so the
          # same hooks run locally and in `nix flake check`.
          inherit (hooksFor pkgs) shellHook;
          packages = [
            pkgs.git
            (treefmtFor pkgs).wrapper
          ]
          ++ (hooksFor pkgs).enabledPackages;
        };
      });

      checks = forAllSystems (pkgs: {
        eval-hm = import ./tests/eval-hm.nix { inherit pkgs; };
        eval-devenv = import ./tests/eval-devenv.nix { inherit pkgs; };
        eval-keys = import ./tests/eval-keys.nix { inherit pkgs; };
        treefmt = (treefmtFor pkgs).check self;
        pre-commit = hooksFor pkgs;
      });
    };
}
