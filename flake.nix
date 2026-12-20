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
      forAllSystems =
        function:
        nixpkgs.lib.genAttrs [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ] (system: function nixpkgs.legacyPackages.${system});
    in
    {
      homeManagerModules.default = import ./modules/home;
      devenvModules.default = import ./modules/devenv;
      lib = import ./lib { inherit (nixpkgs) lib; };

      formatter = forAllSystems (
        pkgs:
        (treefmt-nix.lib.evalModule pkgs {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true;
          programs.prettier.enable = true;
          settings.formatter.prettier.excludes = [ "flake.lock" ];
        }).config.build.wrapper
      );

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          nativeBuildInputs = [
            (treefmt-nix.lib.evalModule pkgs {
              projectRootFile = "flake.nix";
              programs.nixfmt.enable = true;
              programs.prettier.enable = true;
              settings.formatter.prettier.excludes = [ "flake.lock" ];
            }).config.build.wrapper
          ];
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
      });

      checks = forAllSystems (pkgs: {
        eval-hm = import ./tests/eval-hm.nix { inherit pkgs; };
        eval-devenv = import ./tests/eval-devenv.nix { inherit pkgs; };
        eval-keys = import ./tests/eval-keys.nix { inherit pkgs; };
        treefmt =
          (treefmt-nix.lib.evalModule pkgs {
            projectRootFile = "flake.nix";
            programs.nixfmt.enable = true;
            programs.prettier.enable = true;
            settings.formatter.prettier.excludes = [ "flake.lock" ];
          }).config.build.check
            self;
        pre-commit = git-hooks.lib.${pkgs.stdenv.hostPlatform.system}.run {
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
        };
      });
    };
}
