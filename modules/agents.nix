{ config, lib, ... }:

let
  cfg = config.dotfiles.agents;
  inherit (lib) mkOption types;
  languages = lib.filterAttrs (_: text: lib.trim text != "") cfg.languages;
  languageRules = lib.mapAttrsToList (language: _: ''
    Before working with ${language}, read `${config.home.homeDirectory}/.config/agents/${language}.md`.
  '') languages;
  shared = lib.concatStringsSep "\n" (
    [ cfg.conventions ]
    ++ lib.optionals cfg.memory.enable [
      "Shared memory root: `${cfg.memory.vaultDir}`."
      cfg.memory.instructions
    ]
    ++ languageRules
  );
  provider = name: {
    enable = lib.mkEnableOption "shared instructions for ${name}";
    extraInstructions = mkOption {
      type = types.lines;
      default = "";
      description = "Provider-specific instructions appended to the shared rules.";
    };
  };
in
{
  options.dotfiles.agents = {
    conventions = mkOption {
      type = types.lines;
      default = "";
      description = "Global Markdown instructions common to enabled agents.";
    };
    languages = mkOption {
      type = types.attrsOf types.lines;
      default = { };
      description = "Language name to Markdown. Empty entries are dormant.";
    };
    memory = {
      enable = lib.mkEnableOption "shared memory guidance";
      vaultDir = mkOption {
        type = types.str;
        default = "${config.home.homeDirectory}/notes/personal/claude-memory";
        description = "Absolute path to mutable Markdown memory, outside the store.";
      };
      instructions = mkOption {
        type = types.lines;
        default = "";
        description = "How to discover and maintain notes under the shared root.";
      };
    };
    claude = provider "Claude Code";
    codex = provider "Codex";
  };

  config = lib.mkIf (cfg.claude.enable || cfg.codex.enable) {
    assertions = [{
      assertion = lib.all (name: builtins.match "[a-zA-Z0-9_+-]+" name != null)
        (builtins.attrNames languages);
      message = "Use simple language names for dotfiles.agents.languages.";
    }];
    # Keep legacy Claude-only configurations independent of Codex.
    dotfiles.claude.conventions = lib.mkIf cfg.claude.enable
      (shared + "\n" + cfg.claude.extraInstructions);

    # Leave config.toml, project trust, sessions and credentials writable.
    home.file = lib.mapAttrs' (name: text:
      lib.nameValuePair ".config/agents/${name}.md" { inherit text; }
    ) languages // lib.optionalAttrs cfg.codex.enable {
      ".codex/AGENTS.md".text = shared + "\n" + cfg.codex.extraInstructions;
    };
  };
}
