# YubiKey: FIDO2 for disk unlock and SSH keys (ed25519-sk), smartcard apps (PIV,
# OpenPGP, OATH) through pcscd. Access to the key itself needs nothing: systemd's
# udev rules give the logged-in user its FIDO device.
#
# Disk unlock, once per disk, with the key plugged in (asks the LUKS passphrase,
# the FIDO2 PIN, then a touch):
#   sudo systemd-cryptenroll --fido2-device=auto --fido2-with-client-pin=yes <luks partition>
# The passphrase keeps working; without the key, boot asks for it after token-timeout.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.hardware.yubikey;
in
{
  options.my.hardware.yubikey = {
    enable = lib.mkEnableOption "YubiKey tools";
    luksUnlock = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "cryptroot" ];
      description = "LUKS devices (names in boot.initrd.luks.devices) that try an enrolled FIDO2 key first.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      yubikey-manager # ykman: PINs, resets, which apps are on
      libfido2 # fido2-token
    ];
    services.pcscd.enable = true; # ykman's PIV/OpenPGP/OATH commands

    # Also pulls FIDO2 support into the initrd (boot.initrd.systemd.fido2)
    boot.initrd.luks.devices = lib.genAttrs cfg.luksUnlock (_: {
      crypttabExtraOpts = [
        "fido2-device=auto"
        "token-timeout=10s" # key not plugged in: ask for the passphrase after 10 s
      ];
    });
  };
}
