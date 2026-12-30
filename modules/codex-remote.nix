{ config, lib, pkgs, ... }:

# Codex remote control as a user service, so the ChatGPT app can drive Codex on
# this machine with nobody logged in.
#
# This runs the same command as OpenAI's managed daemon (`codex remote-control
# start`), but systemd supervises it and it runs the store's codex. The managed
# daemon only accepts OpenAI's own packaged install and updates itself. Because
# of that, `codex remote-control start` and `stop` refuse to act here: use
# systemctl. `codex remote-control pair` works, since it only needs the socket.
#
# Once per machine, with a ChatGPT login (an API key is not enough):
#
#     codex login --device-auth
#     systemctl --user restart codex-remote
#     codex remote-control pair
#
# Off by default: a paired phone can run commands here as this user. Starting
# at boot rather than at login also needs lingering, which is system config.
let
  cfg = config.dotfiles.codexRemote;
in
{
  options.dotfiles.codexRemote.enable =
    lib.mkEnableOption "Codex remote control as a user service (Linux only)";

  config = lib.mkIf cfg.enable {
    assertions = [{
      assertion = pkgs.stdenv.hostPlatform.isLinux;
      message = "dotfiles.codexRemote needs systemd; on macOS pair from the ChatGPT desktop app.";
    }];

    systemd.user.services.codex-remote = {
      Unit = {
        Description = "Codex remote control";
        After = [ "network-online.target" ];
        Wants = [ "network-online.target" ];
        # A switch can be started from a remote Codex session, and a restart
        # would kill it. A new codex is picked up at the next manual restart
        # or boot.
        X-RestartIfChanged = "false";
        X-StopIfChanged = "false";
      };
      Service = {
        ExecStart = "${config.programs.codex.package}/bin/codex app-server --remote-control --listen unix://";
        # The user manager's PATH is minimal; Codex runs the user's own tools.
        # bubblewrap first: Codex's Linux sandbox needs `bwrap` on PATH, and
        # without it the app-server starts but can't sandbox commands.
        Environment = "PATH=${lib.concatStringsSep ":" [
          "${pkgs.bubblewrap}/bin"
          "${config.home.profileDirectory}/bin"
          "/etc/profiles/per-user/%u/bin"
          "/run/wrappers/bin"
          "/run/current-system/sw/bin"
          "/usr/local/bin"
          "/usr/bin"
          "/bin"
        ]}";
        WorkingDirectory = "%h";
        Restart = "always";
        RestartSec = 30;
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
