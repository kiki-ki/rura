#!/usr/bin/env zsh

zmodload zsh/zpty zsh/zselect

local root=${0:A:h:h} tmp=$(mktemp -d)
trap 'zpty -d shell 2>/dev/null; rm -rf $tmp' EXIT

mkdir $tmp/work
cat > $tmp/rc.zsh <<EOF
PS1='READY> '
unset zle_bracketed_paste
export RURA_MEMORY_DIR=$tmp/memories
source $root/rura.plugin.zsh
autoload -Uz compinit && compinit -u -d $tmp/zcompdump
EOF

typeset -gi failures=0

# Times out so a shell stuck on a question fails instead of hanging
wait_prompt() {
  local chunk deadline=$(( SECONDS + 10 ))
  REPLY=
  while (( SECONDS < deadline )); do
    if zpty -rt shell chunk; then
      REPLY+=$chunk
      [[ $REPLY == *'READY> '* ]] && return 0
    else
      zselect -t 5
    fi
  done
  print "FAIL no prompt within 10s: ${(q+)REPLY}"
  exit 1
}

run() {
  zpty -w shell "$1"
  wait_prompt
}

# -f: system rc files may ask questions (compinit on Ubuntu)
# An inherited FPATH could load an installed _rura instead of this one
zpty shell "env -u FPATH zsh -f -i"
run "source $tmp/rc.zsh"

expect() {
  local name=$1 pattern=$2
  if [[ $REPLY == $~pattern ]]; then
    print "ok   $name"
  else
    print "FAIL $name: ${(q+)REPLY}"
    (( failures++ ))
  fi
}

expect_pwd() {
  run 'print -r -- "pwd=$PWD"'
  expect $1 "*pwd=$2"$'\r'"*"
}

run "rura add $tmp/work work"
run 'rura @work'
expect_pwd 'jumping changes the shell directory' ${tmp:A}/work

run 'rura list'
expect 'list on a terminal adds only colors' '*[^}]  @work *'

run 'cd /'
run $'rura @wo\t'
expect_pwd 'tab completes the memory name' ${tmp:A}/work

run "rura add $tmp/work a:b"
run 'cd /'
run $'rura @a\t'
expect_pwd 'tab completes a name containing a colon' ${tmp:A}/work

run $'rura delete @wo\t<<< y'
expect 'tab completes delete with a leading @' '*Forgot: @work*'

if (( failures )); then
  print "\n$failures failure(s)"
  exit 1
fi
print "\nall passed"
