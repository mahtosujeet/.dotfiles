# vim:foldmethod=marker
#
# Order matters: env → helpers → prompt → completion → keybinds →
# functions → aliases → tool init → plugins (syntax-highlighting LAST).

#: Environment {{{
export PATH="$PATH:$HOME/.local/bin:$HOME/.pyenv/shims"
export EDITOR='nvim'

# History
export HISTFILE=~/.cache/zhistory
export HISTSIZE=10000          # lines kept in memory
export SAVEHIST=10000          # lines written to $HISTFILE (was 1000 — bumped to match)

setopt INC_APPEND_HISTORY      # write to history immediately, not on shell exit
setopt APPEND_HISTORY
setopt HIST_IGNORE_ALL_DUPS    # remove older duplicates, keep only the latest
setopt HIST_IGNORE_DUPS        # ignore a command identical to the previous one
setopt HIST_FIND_NO_DUPS       # skip duplicates while searching history
setopt HIST_SAVE_NO_DUPS       # don't write duplicates to the history file
setopt HIST_IGNORE_SPACE       # ignore commands that start with a space
#}}}

#: Helpers {{{
# Succeeds if $1 is an external command in $PATH. Used to guard optional
# tool setup so a missing binary never breaks shell startup.
have() { (( $+commands[$1] )) }
#}}}

#: Look and Feel {{{
# Truecolor
[[ "$COLORTERM" == (24bit|truecolor) || "${terminfo[colors]}" -eq 16777216 ]] \
  || zmodload zsh/nearcolor

# Prompt
if have starship; then
  eval "$(starship init zsh)"
fi

# VS Code shell integration (only inside the VS Code terminal, if `code` exists)
if [[ "$TERM_PROGRAM" == "vscode" ]] && have code; then
  . "$(code --locate-shell-integration-path zsh)"
fi
#}}}

#: Completions {{{
autoload -Uz compinit promptinit
# Rebuild + security-check the completion cache at most once a day for faster
# startup; otherwise reuse the existing dump with -C.
if [[ -n ${HOME}/.zcompdump(#qN.mh+24) ]]; then
  compinit
else
  compinit -C
fi

# case-insensitive path completion
# NOTE: doesn't play well with the autosuggest tab keybinding
zstyle ':completion:*' matcher-list \
  'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' \
  'm:{[:lower:][:upper:]}={[:upper:][:lower:]} l:|=* r:|=*'

zstyle ':completion:*' menu select                # menu-style autocomplete
zstyle ':completion::complete:*' gain-privileges 1 # completions under sudo
#}}}

#: Keybindings {{{
bindkey -v
KEYTIMEOUT=1

# zkbd-compatible key hash. To add other keys, see: man 5 terminfo
typeset -g -A key
key[Home]="${terminfo[khome]}"
key[End]="${terminfo[kend]}"
key[Insert]="${terminfo[kich1]}"
key[Backspace]="${terminfo[kbs]}"
key[Delete]="${terminfo[kdch1]}"
key[Up]="${terminfo[kcuu1]}"
key[Down]="${terminfo[kcud1]}"
key[Left]="${terminfo[kcub1]}"
key[Right]="${terminfo[kcuf1]}"
key[PageUp]="${terminfo[kpp]}"
key[PageDown]="${terminfo[knp]}"
key[Shift-Tab]="${terminfo[kcbt]}"

[[ -n "${key[Home]}"      ]] && bindkey -- "${key[Home]}"      beginning-of-line
[[ -n "${key[End]}"       ]] && bindkey -- "${key[End]}"       end-of-line
[[ -n "${key[Insert]}"    ]] && bindkey -- "${key[Insert]}"    overwrite-mode
[[ -n "${key[Backspace]}" ]] && bindkey -- "${key[Backspace]}" backward-delete-char
[[ -n "${key[Delete]}"    ]] && bindkey -- "${key[Delete]}"    delete-char
[[ -n "${key[Left]}"      ]] && bindkey -- "${key[Left]}"      backward-char
[[ -n "${key[Right]}"     ]] && bindkey -- "${key[Right]}"     forward-char
[[ -n "${key[PageUp]}"    ]] && bindkey -- "${key[PageUp]}"    beginning-of-buffer-or-history
[[ -n "${key[PageDown]}"  ]] && bindkey -- "${key[PageDown]}"  end-of-buffer-or-history
[[ -n "${key[Shift-Tab]}" ]] && bindkey -- "${key[Shift-Tab]}" reverse-menu-complete

# Only show past commands matching what's typed up to the cursor on Up/Down.
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
[[ -n "${key[Up]}"   ]] && bindkey -- "${key[Up]}"   up-line-or-beginning-search
[[ -n "${key[Down]}" ]] && bindkey -- "${key[Down]}" down-line-or-beginning-search

# Ensure the terminal is in application mode while zle is active so the
# $terminfo values above are valid.
if (( ${+terminfo[smkx]} && ${+terminfo[rmkx]} )); then
  autoload -Uz add-zle-hook-widget
  function zle_application_mode_start { echoti smkx }
  function zle_application_mode_stop { echoti rmkx }
  add-zle-hook-widget -Uz zle-line-init   zle_application_mode_start
  add-zle-hook-widget -Uz zle-line-finish zle_application_mode_stop
fi

# Tab accepts the current autosuggestion (widget is provided by
# zsh-autosuggestions, loaded later — resolved at keypress time).
bindkey '\t' autosuggest-accept
#}}}

#: Functions {{{
# ex — extract almost any archive.  usage: ex <file>
ex() {
  if [ -f "$1" ]; then
    case "$1" in
      *.tar.bz2)   tar xjf "$1"   ;;
      *.tar.gz)    tar xzf "$1"   ;;
      *.bz2)       bunzip2 "$1"   ;;
      *.rar)       unrar x "$1"   ;;
      *.gz)        gunzip "$1"    ;;
      *.tar)       tar xf "$1"    ;;
      *.tbz2)      tar xjf "$1"   ;;
      *.tgz)       tar xzf "$1"   ;;
      *.zip)       unzip "$1"     ;;
      *.Z)         uncompress "$1";;
      *.7z)        7z x "$1"      ;;
      *.deb)       ar x "$1"      ;;
      *.tar.xz)    tar xf "$1"    ;;
      *.tar.zst)   tar xf "$1"    ;;
      *)           echo "'$1' cannot be extracted via ex()" ;;
    esac
  else
    echo "'$1' is not a valid file"
  fi
}

# Ghostscript PDF size presets
_pdf_compress() {  # $1=preset  $2=suffix  $3=infile
  local infile="$3"
  local outfile="${infile%.*}-$2.pdf"
  gs -sDEVICE=pdfwrite -dCompatibilityLevel=1.4 \
     -dPDFSETTINGS="/$1" \
     -dNOPAUSE -dBATCH -dQUIET \
     -sOutputFile="$outfile" "$infile" \
    && echo "Created $outfile"
}
pdf_low()  { _pdf_compress screen  low  "$1" }  # ~72dpi,  smallest
pdf_mid()  { _pdf_compress ebook   mid  "$1" }  # ~150dpi, balanced
pdf_high() { _pdf_compress printer high "$1" }  # ~300dpi, print

# yazi wrapper: cd into the directory yazi was left in on exit
yazi() {
  local cwd_file="/tmp/yazi-cwd-$USER"
  command yazi --cwd-file="$cwd_file" "$@"
  if [[ -f "$cwd_file" ]]; then
    cd "$(cat "$cwd_file")"
    rm -f "$cwd_file"
  fi
}
#}}}

#: Aliases {{{
# --- hardware
alias gpu="lspci | grep -E 'VGA|3D'"

# --- navigation / grep
alias grep="grep --color"
alias ..="cd .."
alias ...="cd ../.."

# --- ls: prefer eza, fall back to coreutils ls (consolidated; no more
#     duplicate definitions overriding each other)
if have eza; then
  alias ls='eza -1   --icons=auto --group-directories-first'          # short list
  alias l='eza  -lh  --icons=auto --group-directories-first'          # long list
  alias la='eza -a   --icons=auto --group-directories-first'          # all
  alias ll='eza -lha --icons=auto --sort=name --group-directories-first' # long list all
  alias lt='eza --icons=auto --tree --git-ignore --group-directories-first' # tree
else
  alias ls="ls --color"
  alias l="ls -la"
  alias la="ls -a"
  alias ll="ls -l"
fi

# --- pacman / paru
alias p=paru
alias y=yay
alias sps="sudo pacman -S --needed"
alias spsd="sudo pacman -S --needed --asdeps"
alias spss="sudo pacman -Ss"
alias spsi="sudo pacman -Si"
alias sprns="sudo pacman -Rns"
alias pqs="pacman -Qs"
alias pqi="pacman -Qi"
alias outdated="paru -Sy && paru -Qu"
alias resedue="paru -Qdt"
alias clean="sudo pacman -Rns \$(paru -Qdtq)"

# --- tmux
alias t="tmux attach || tmux new-session"
alias ta="tmux attach-session -t"   # usage: ta project-name
alias tl="tmux list-sessions"
alias tk="tmux kill-session -t"     # usage: tk project-name

# --- yt-dlp
alias ytv='yt-dlp --embed-subs --sub-lang en,hi,es --merge-output-format mp4\
  -f "bestvideo+bestaudio/best" --no-playlist'
alias ytvp='yt-dlp --embed-subs --sub-lang en,hi,es --merge-output-format mp4\
  -f "bestvideo+bestaudio/best"'
alias yta="yt-dlp -x --audio-format best --audio-quality 0 --embed-thumbnail --no-playlist"
alias ytap="yt-dlp -x --audio-format best --audio-quality 0 --embed-thumbnail --ignore-errors\
  --continue --no-overwrites"
alias ytvpr='yt-dlp --proxy "http://edcguest:edcguest@172.31.102.14:3128/" --embed-subs --sub-lang en,hi,es --merge-output-format mp4\
  -f "bestvideo+bestaudio/best" --no-playlist'

# --- git
alias g="git"
alias ga="git add"
alias gp="git push"
alias gd="git diff"
alias gs="git status"
alias gcm="git commit -m"
alias gco="git checkout"
alias lg="lazygit"
alias lgdf="lazygit --git-dir=$HOME/.dotfiles --work-tree=$HOME"

# --- vpn
alias vc="protonvpn-cli c -f"
alias vd="protonvpn-cli d"

# --- misc
alias vi=nvim
alias vim=neovide_hide_terminal.sh
alias se=sudoedit
alias tree="tree -I 'node_modules|__pycache__'"
alias history="fc -li 1"
alias webcam="mpv av://v4l2:/dev/video0 --profile=low-latency --untimed"
alias f=yazi
alias np=pnpm
alias ld=lazydocker
alias venv="source .venv/bin/activate"
#}}}

#: Tool init {{{
# zoxide — smarter cd (remaps `cd`); guard so a missing binary doesn't break cd
if have zoxide; then
  eval "$(zoxide init zsh --cmd=cd)"
fi

# DMS shell completions
if have dms; then
  eval "$(dms completion zsh)"
fi
#}}}

#: Plugins {{{
# Fetch + source plugins straight from GitHub into a local dir.
ZSH_PLUGIN_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/zsh-plugins"

load_plugin() {
  local repo_url="$1"
  local plugin_name="${repo_url##*/}"
  local target_dir="$ZSH_PLUGIN_DIR/$plugin_name"
  local init_script="$target_dir/$plugin_name.zsh"

  if [ ! -d "$target_dir" ]; then
    echo "Installing plugin $plugin_name from GitHub..."
    git clone --depth 1 "$repo_url" "$target_dir" || return 1
  fi

  if [ -f "$init_script" ]; then
    source "$init_script"
  else
    # Fallback when the entry script doesn't match the folder name.
    local fallback
    fallback=$(find "$target_dir" -maxdepth 1 \( -name "*.plugin.zsh" -o -name "*.zsh" \) | head -n 1)
    [ -n "$fallback" ] && source "$fallback"
  fi
}

# Only attempt plugin loading if git is available.
if have git; then
  mkdir -p "$ZSH_PLUGIN_DIR"

  ZSH_AUTOSUGGEST_STRATEGY=(history completion)
  load_plugin "https://github.com/zsh-users/zsh-autosuggestions"

  # zsh-syntax-highlighting MUST be sourced last (after all widgets/keybinds).
  load_plugin "https://github.com/zsh-users/zsh-syntax-highlighting"
fi
#}}}

#: Local / commented toggles {{{
# Run fastfetch only inside kitty
if [[ "$TERM" == "xterm-kitty" ]]; then
    # fastfetch
fi

# MNNIT proxy
# export http_proxy="http://edcguest:edcguest@172.31.102.29:3128/"
# export https_proxy="http://edcguest:edcguest@172.31.102.29:3128/"
# export HTTP_PROXY="http://edcguest:edcguest@172.31.102.29:3128/"
# export HTTPS_PROXY="http://edcguest:edcguest@172.31.102.29:3128/"

# NVM
# [ -f /usr/share/nvm/init-nvm.sh ] && source /usr/share/nvm/init-nvm.sh

# conda
# source "/opt/miniconda3/etc/profile.d/conda.sh"
#}}}

