{ lib }:
let
  inherit (import ./discover.nix { inherit lib; }) normalizeEntry isStandalone;

  entries = skills: lib.mapAttrs normalizeEntry skills;

  root =
    field: manifest: entry:
    let
      declared = entry.${field};
    in
    if declared == false then
      null
    else if declared == true then
      entry.path
    else if builtins.isString declared then
      entry.path + "/${declared}"
    else if builtins.pathExists (entry.path + "/${manifest}") then
      entry.path
    else
      null;

  rootString =
    field: manifest: entry:
    let
      declared = entry.${field};
      base = toString entry.path;
    in
    if declared == false then
      null
    else if declared == true then
      base
    else if builtins.isString declared then
      "${base}/${declared}"
    else if builtins.pathExists (entry.path + "/${manifest}") then
      base
    else
      null;

  skillRootString =
    entry:
    let
      base = toString entry.path;
    in
    if isStandalone entry.path then
      base
    else if entry.subdir == "" then
      base
    else
      "${base}/${entry.subdir}";

  # A plugin that contains the Source's skill root already carries those
  # skills; flattening them again would load the same instructions twice.
  pluginContainsSkills =
    entry:
    let
      pluginRoot = rootString "claudePlugin" ".claude-plugin/plugin.json" entry;
      skillRoot = skillRootString entry;
    in
    pluginRoot != null && (pluginRoot == skillRoot || lib.hasPrefix "${pluginRoot}/" skillRoot);

  collect =
    field: manifest: skills:
    lib.filterAttrs (_: value: value != null) (
      lib.mapAttrs (_: entry: root field manifest entry) (entries skills)
    );
in
{
  claudePlugins = collect "claudePlugin" ".claude-plugin/plugin.json";

  claudeMarketplaces = collect "claudeMarketplace" ".claude-plugin/marketplace.json";

  claudeSkillsWithoutPlugins =
    skills:
    let
      normalized = entries skills;
    in
    lib.filterAttrs (name: _: !(pluginContainsSkills normalized.${name})) skills;
}
