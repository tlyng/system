# School (Google Workspace): Google Chrome, a "Skole" launcher entry that opens
# Chrome on Google Classroom, and LibreOffice with Norwegian/English spell checking
# for .docx/.pptx from teachers and offline work. Sign in to Chrome with the school
# account (bookmarks, school extensions, Docs Offline).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.profiles.education;

  classroomIcon = pkgs.fetchurl {
    url = "https://www.gstatic.com/images/branding/product/2x/classroom_96dp.png";
    hash = "sha256-4IeXf2aiusVOrftssNVg8paAWQDpO6aUYOYdzCfQ8nc=";
  };

  skole = pkgs.makeDesktopItem {
    name = "skole";
    desktopName = "Skole";
    genericName = "Google Classroom";
    comment = "Google Classroom i Chrome";
    exec = "${lib.getExe pkgs.google-chrome} --new-window https://classroom.google.com";
    icon = classroomIcon;
    categories = [
      "Education"
      "Network"
    ];
    keywords = [
      "classroom"
      "google"
      "skole"
      "school"
    ];
  };
in
{
  options.my.profiles.education.enable = lib.mkEnableOption "school apps (Google Workspace)";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      google-chrome
      skole
      libreoffice-fresh
      hunspell
      hunspellDicts.nb_NO
      hunspellDicts.nn_NO
      hunspellDicts.en_US
    ];
  };
}
