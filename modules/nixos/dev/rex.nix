# Rex (Superlogical): terminal sessions that live on in a server and are picked up
# from the Rex apps (iOS, macOS; the Linux app is not out yet) over SSH.
#
# A personal server under my own account, from Rex's home-manager module: the NixOS
# module's shared server runs every session as a separate `rex` account. Lingering
# starts it at boot and keeps it, and its sessions, alive across logouts.
{
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = config.my.dev.rex;
  user = config.my.user.name;
in
{
  options.my.dev.rex.enable = lib.mkEnableOption "the Rex server for my account";

  config = lib.mkIf cfg.enable {
    users.users.${user}.linger = true;

    home-manager.users.${user} = {
      imports = [ inputs.rex.homeManagerModules.default ];
      programs.rex = {
        enable = true; # rex CLI, xterm-rex terminfo in ~/.terminfo
        # home-manager doesn't own ~/.ssh/config here; the guard goes system-wide below
        sshGuard = false;
      };
      services.rex.enable = true;
    };

    # ssh from inside a Rex terminal announces xterm-256color to hosts without
    # Rex's terminfo entry (what Rex's NixOS module does; NixOS never reads
    # /etc/ssh/ssh_config.d, where the .deb/.rpm put this file)
    programs.ssh.extraConfig = lib.mkAfter ''
      Include ${config.home-manager.users.${user}.programs.rex.package}/share/rex/ssh_config.d/50-rex.conf
    '';
  };
}
