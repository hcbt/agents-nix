{ lib }:
let
  discoverLib = import ./discover.nix { inherit lib; };
  bundleLib = import ./bundle.nix { inherit lib; };
  installLib = import ./install.nix { inherit lib; };
  fileKeysLib = import ./file-keys.nix { inherit lib; };
  claudeLib = import ./claude.nix { inherit lib; };
in
{
  inherit (discoverLib)
    discover
    setFrontmatterName
    isStandalone
    normalizeEntry
    ;
  inherit (bundleLib) bundle;
  inherit (installLib) mkProjectHook markerName;
  inherit (fileKeysLib) camelToSnake toFileKeys;
  inherit (claudeLib) claudePlugins claudeMarketplaces claudeSkillsWithoutPlugins;
}
