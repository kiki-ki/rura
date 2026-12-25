# ⚡ Rura - A simple zsh plugin to memorize and jump to directories

typeset -g RURA_VERSION="0.3.0"
typeset -g RURA_MEMORY_DIR="${RURA_MEMORY_DIR:-$HOME/.rura}"

() {
  emulate -L zsh
  local functions_dir="${1:A:h}/functions"
  (( ${fpath[(Ie)$functions_dir]} )) || fpath+=( "$functions_dir" )
  autoload -Uz "$functions_dir/rura"
} "${ZERO:-${(%):-%x}}" # plugin managers that eval the file set ZERO
