# Obsidian + the host's vault. The app rewrites its vault
# registry (obsidian.json) at runtime, so we SEED it via activation instead of
# managing the file read-only: register an existing vault if absent,
# then leave the file to the app. Desktop-only (headless boxes can't run it),
# and off where dotfiles.obsidianApp = false. Continuous sync is a separate
# concern: modules/obsidian-sync.nix runs the headless client, and the app is
# then only an editor -- never connect both to the same vault.
{ config, lib, pkgs, ... }:
let
  # The vault path applies even when the app handles Sync itself.
  vault = lib.escapeShellArg config.dotfiles.obsidianSync.vaultPath;
  cfgDir =
    if pkgs.stdenv.hostPlatform.isDarwin
    then "Library/Application Support/obsidian"
    else ".config/obsidian";
in
{
  config = lib.mkIf (config.dotfiles.desktop.enable && config.dotfiles.obsidianApp) {
    home.packages = [ pkgs.obsidian ];

    # The vault dir itself is created by Obsidian Sync when the user attaches
    # the vault — we deliberately do NOT mkdir it (an empty pre-made dir just
    # confuses first-sync). Registry is seeded only once the vault exists.
    home.activation.obsidianVault = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ -d ${vault} ]; then
      obsCfg="$HOME/${cfgDir}/obsidian.json"
      run mkdir -p "$(dirname "$obsCfg")"
      if [ ! -s "$obsCfg" ]; then
        vid=$(${pkgs.coreutils}/bin/head -c8 /dev/urandom | ${pkgs.coreutils}/bin/od -An -tx1 | ${pkgs.coreutils}/bin/tr -d ' \n')
        run ${pkgs.coreutils}/bin/printf '{"vaults":{"%s":{"path":"%s","open":true}}}' \
          "$vid" ${vault} > "$obsCfg"
      elif ! ${pkgs.jq}/bin/jq -e --arg p ${vault} \
             '.vaults[]? | select(.path == $p)' "$obsCfg" >/dev/null; then
        vid=$(${pkgs.coreutils}/bin/head -c8 /dev/urandom | ${pkgs.coreutils}/bin/od -An -tx1 | ${pkgs.coreutils}/bin/tr -d ' \n')
        tmp=$(${pkgs.coreutils}/bin/mktemp)
        ${pkgs.jq}/bin/jq --arg id "$vid" --arg p ${vault} \
          '.vaults[$id] = {path: $p, open: true}' "$obsCfg" > "$tmp" \
          && run mv "$tmp" "$obsCfg"
      fi
      fi
    '';
  };
}
