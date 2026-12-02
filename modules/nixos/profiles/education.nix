# School (Google Workspace): Google Chrome, a "Skole" launcher entry that opens
# Chrome on Google Classroom, and LibreOffice with Norwegian/English spell checking
# for .docx/.pptx from teachers and offline work. Sign in to Chrome with the school
# account (bookmarks, school extensions, Docs Offline).
{ config, lib, pkgs, ... }:
let
  cfg = config.my.profiles.education;
  offload = config.my.hardware.nvidia.enable && config.my.hardware.nvidia.prime.offload;

  # Hybrid laptops: Chrome renders on the NVIDIA dGPU (PRIME render offload; frames
  # are copied to the iGPU that drives the screen). Tested on xps: only ANGLE on
  # Vulkan moves Chrome's GPU process to NVIDIA; with the default GL path it stays
  # on Intel, and forcing NVIDIA's EGL breaks buffer sharing (eglCreateImage fails).
  # The env goes into Chrome's own launcher script, which its .desktop entries call
  # by absolute path.
  chrome =
    if offload then
      (pkgs.google-chrome.override {
        # Only the last --enable-features counts: repeat the launcher's Wayland one
        commandLineArgs = "--use-angle=vulkan --enable-features=WaylandWindowDecorations,Vulkan,DefaultANGLEVulkan,VulkanFromANGLE";
      }).overrideAttrs
        (old: {
        postFixup = (old.postFixup or "") + ''
          substituteInPlace $out/bin/google-chrome-stable \
            --replace-fail "export CHROME_WRAPPER=" "${offloadExports}
          export CHROME_WRAPPER="
        '';
      })
    else
      pkgs.google-chrome;
  offloadExports = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (k: v: "export ${k}=${v}") {
      __NV_PRIME_RENDER_OFFLOAD = "1";
      __NV_PRIME_RENDER_OFFLOAD_PROVIDER = "NVIDIA-G0";
      __GLX_VENDOR_LIBRARY_NAME = "nvidia";
      __VK_LAYER_NV_optimus = "NVIDIA_only";
    }
  );

  classroomIcon = pkgs.fetchurl {
    url = "https://www.gstatic.com/images/branding/product/2x/classroom_96dp.png";
    hash = "sha256-4IeXf2aiusVOrftssNVg8paAWQDpO6aUYOYdzCfQ8nc=";
  };

  skole = pkgs.makeDesktopItem {
    name = "skole";
    desktopName = "Skole";
    genericName = "Google Classroom";
    comment = "Google Classroom i Chrome";
    exec = "${chrome}/bin/google-chrome-stable --new-window https://classroom.google.com";
    icon = classroomIcon;
    categories = [ "Education" "Network" ];
    keywords = [ "classroom" "google" "skole" "school" ];
  };
in
{
  options.my.profiles.education.enable = lib.mkEnableOption "school apps (Google Workspace)";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      chrome
      skole
      libreoffice-fresh
      hunspell
      hunspellDicts.nb_NO
      hunspellDicts.nn_NO
      hunspellDicts.en_US
    ];
  };
}
