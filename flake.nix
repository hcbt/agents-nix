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
    }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];

      forAllSystems = lib.genAttrs systems;

      nixpkgsFor = forAllSystems (system: nixpkgs.legacyPackages.${system});

      treefmtStack = forAllSystems (
        system:
        treefmt-nix.lib.evalModule nixpkgsFor.${system} {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true;
          programs.prettier.enable = true;
          settings.formatter.prettier.excludes = [ "flake.lock" ];
        }
      );

      gitHooks = forAllSystems (
        system:
        git-hooks.lib.${system}.run {
          src = ./.;
          hooks = {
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
        }
      );
    in
    {
      homeManagerModules.default = import ./modules/home;
      devenvModules.default = import ./modules/devenv;
      lib = import ./lib { inherit lib; };

      formatter = forAllSystems (system: treefmtStack.${system}.config.build.wrapper);

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgsFor.${system};
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = [ treefmtStack.${system}.config.build.wrapper ];
            buildInputs = with pkgs; [
              actionlint
              deadnix
              git
              markdownlint-cli2
              prek
              statix
              typos
              yamllint
            ];
          };
        }
      );

      checks = forAllSystems (system: {
        eval-hm = import ./tests/eval-hm.nix { pkgs = nixpkgsFor.${system}; };
        eval-devenv = import ./tests/eval-devenv.nix { pkgs = nixpkgsFor.${system}; };
        eval-keys = import ./tests/eval-keys.nix { pkgs = nixpkgsFor.${system}; };
        treefmt = treefmtStack.${system}.config.build.check self;
        pre-commit = gitHooks.${system};
      });
    };
}
