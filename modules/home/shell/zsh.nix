{
  config,
  lib,
  pkgs,
  osConfig,
  ...
}:
let
  cfg = config.my.shell;
in
{
  options.my.shell = {
    enable = lib.mkEnableOption "zsh with starship, fzf, zoxide, atuin and direnv";
    # Off for Andrea on xps: she has no checkout of this repo (my.repoPath is
    # under my.user.name's home) and no use for git/kubectl helpers.
    dev.enable = lib.mkOption {
      type = lib.types.bool;
      default = config.my.git.enable;
      defaultText = lib.literalExpression "config.my.git.enable";
      description = "git/go/kubectl shell plugins and aliases, and rebuild/update from my.repoPath.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      dotDir = "${config.xdg.configHome}/zsh";
      history = {
        size = 100000;
        path = "${config.xdg.stateHome}/zsh/history";
        ignoreDups = true;
        share = true;
      };

      shellAliases = {
        cat = "bat";
        # programs.eza (shell/cli.nix) aliases `eza` to `eza --icons auto`; these expand through it
        ls = "eza --group-directories-first";
        ll = "eza -l --git --group-directories-first";
        la = "eza -la --git --group-directories-first";
        lt = "eza --tree --level=2";
        cd = "z";
      }
      // lib.optionalAttrs cfg.dev.enable {
        # difftastic for show/log too (git only uses diff.external for `git diff`)
        gsh = "git show --ext-diff";
        glgp = "git log --stat --patch --ext-diff";
        gdl = "git log --patch --ext-diff";
        k = "kubecolor";
        kubectl = "kubecolor";
        rebuild = "nh os switch ${osConfig.my.repoPath}";
        update = "nh os switch --update ${osConfig.my.repoPath}";
      };

      # Only for its plugins (gst, gd, glog, ...); starship draws the prompt
      oh-my-zsh = {
        enable = cfg.dev.enable;
        theme = "";
        plugins = [
          "git"
          "golang"
          "kubectl"
        ];
      };

      initContent = ''
        bindkey -e

        # -- fzf: use fd, preview with bat/eza --
        show_file_or_dir_preview="if [ -d {} ]; then eza --tree --color=always {} | head -200; else bat -n --color=always --line-range :500 {}; fi"

        export FZF_CTRL_T_OPTS="--preview '$show_file_or_dir_preview'"
        export FZF_ALT_C_OPTS="--preview 'eza --tree --color=always {} | head -200'"

        _fzf_compgen_path() {
          fd --hidden --exclude .git . "$1"
        }

        _fzf_compgen_dir() {
          fd --type=d --hidden --exclude .git . "$1"
        }

        _fzf_comprun() {
          local command=$1
          shift

          case "$command" in
            cd)           fzf --preview 'eza --tree --color=always {} | head -200' "$@" ;;
            export|unset) fzf --preview "eval 'echo \$'{}"         "$@" ;;
            ssh)          fzf --preview 'dig {}'                   "$@" ;;
            *)            fzf --preview "$show_file_or_dir_preview" "$@" ;;
          esac
        }

        source ${pkgs.fzf-git-sh}/share/fzf-git-sh/fzf-git.sh
      ''
      + lib.optionalString cfg.dev.enable ''

        # kubecolor's bundled _kubecolor registers itself for `kubectl`, not
        # `kubecolor`, so `k`/`kubectl` (aliased to kubecolor) got no completion
        compdef kubecolor=kubectl
      '';
    };

    programs.fzf = {
      enable = true;
      defaultCommand = "fd --hidden --strip-cwd-prefix --exclude .git";
      fileWidget.command = "fd --hidden --strip-cwd-prefix --exclude .git";
      changeDirWidget.command = "fd --type=d --hidden --strip-cwd-prefix --exclude .git";
      historyWidget.command = ""; # atuin owns Ctrl-R
    };

    programs.starship = {
      enable = true;
      settings = {
        add_newline = false;
        command_timeout = 1000;
        format = "$directory$git_branch$git_status$nix_shell$kubernetes$golang$rust$python$nodejs$cmd_duration$line_break$character";
        directory.truncation_length = 4;
        kubernetes.disabled = false;
        nix_shell.format = "via [$symbol$name]($style) ";
      };
    };

    programs.zoxide.enable = true;

    programs.atuin = {
      enable = true;
      flags = [ "--disable-up-arrow" ];
      settings = {
        style = "compact";
        inline_height = 20;
        enter_accept = false;
      };
    };

    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
      silent = true;
    };
  };
}
