{
  config,
  lib,
  osConfig,
  ...
}:
let
  cfg = config.my.git;
  user = osConfig.my.user;
in
{
  options.my.git.enable = lib.mkEnableOption "git and jj with difftastic, lazygit, jjui and gh";

  config = lib.mkIf cfg.enable {
    programs.git = {
      enable = true;
      lfs.enable = true;
      settings = {
        user.name = user.fullName;
        user.email = user.email;
        init.defaultBranch = "main";
        pull.rebase = true;
        push.autoSetupRemote = true;
        rebase.autoStash = true;
        diff.algorithm = "histogram";
        diff.colorMoved = "default";
        core.whitespace = "trailing-space,space-before-tab";
        rerere.enabled = true;
      };
    };

    # Structural, syntax-aware diffs. `git diff` uses it directly; log/show need
    # --ext-diff, which the gsh/glgp/gdl aliases add (see shell/zsh.nix).
    programs.difftastic = {
      enable = true;
      git.enable = true;
      git.mode = "both"; # diff.external + `git difftool`
      options = {
        color = "always"; # git pipes it into less, so it can't detect the tty
        background = "dark";
        display = "side-by-side";
      };
    };

    programs.lazygit = {
      enable = true;
      # `|` in lazygit cycles between difftastic and plain git diffs
      settings.git.diffRenderers = [
        {
          type = "extDiff";
          name = "difftastic";
          command = "difft --color=always";
        }
        {
          type = "rawGit";
          name = "git";
        }
      ];
    };
    programs.gh.enable = true;

    # Merges by syntax tree for the languages it knows, so parallel agent branches
    # conflict less; everything else falls back to git's own merge
    # (it also sets merge.conflictStyle = diff3: it needs the full base in conflicts)
    programs.mergiraf = {
      enable = true;
      enableGitIntegration = true;
      enableJujutsuIntegration = true; # jj's merge editor: `jj resolve` tries it first
    };

    # Jujutsu: changes keep a stable ID across rewrites, so a stack of small changes
    # can be edited anywhere and everything above rebases by itself. `jj git init
    # --colocate` in an existing repo keeps git (and lazygit, gh) working beside it.
    programs.jujutsu = {
      enable = true;
      settings = {
        user = {
          inherit (user) email;
          name = user.fullName;
        };
        ui = {
          diff-formatter = [
            "difft"
            "--color=always"
            "$left"
            "$right"
          ];
          default-command = "log";
        };
      };
    };
    programs.jjui.enable = true; # lazygit for jj
  };
}
