{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.shell;
in
{
  options.my.shell.enable = lib.mkEnableOption "zsh with starship, fzf, zoxide, atuin and direnv";

  config = lib.mkIf cfg.enable {
    home.file.".zsh/fzf-git.sh".source = ./fzf-git.sh;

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
        # difftastic for show/log too (git only uses diff.external for `git diff`)
        gsh = "git show --ext-diff";
        glgp = "git log --stat --patch --ext-diff";
        gdl = "git log --patch --ext-diff";
        k = "kubecolor";
        kubectl = "kubecolor";
        rebuild = "nh os switch ~/src/github.com/tlyng/system";
        update = "nh os switch --update ~/src/github.com/tlyng/system";
      };

      # Only for its plugins (gst, gd, glog, ...); starship draws the prompt
      oh-my-zsh = {
        enable = true;
        theme = "";
        plugins = [
          "git"
          "golang"
          "kubectl"
        ];
      };

      initContent = ''
        bindkey -e

        # kubecolor's bundled _kubecolor registers itself for `kubectl`, not
        # `kubecolor`, so `k`/`kubectl` (aliased to kubecolor) got no completion
        compdef kubecolor=kubectl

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

        source ~/.zsh/fzf-git.sh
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
