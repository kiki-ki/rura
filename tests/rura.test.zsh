#!/usr/bin/env zsh

local tmp=$(mktemp -d)
trap 'rm -rf $tmp' EXIT
export RURA_MEMORY_DIR=$tmp/memories
source ${0:A:h:h}/rura.plugin.zsh

# rura stores resolved paths, and the temp dir is a symlink on macOS
local dirs=${tmp:A}/dirs

typeset -gi failures=0

assert_eq() {
  local name=$1 expected=$2 actual=$3
  if [[ $actual == $expected ]]; then
    print "ok   $name"
  else
    print "FAIL $name: expected ${(q-)expected}, got ${(q-)actual}"
    (( failures++ ))
  fi
}

fresh() {
  rm -rf $RURA_MEMORY_DIR $dirs
  mkdir -p $RURA_MEMORY_DIR $dirs/{work,'my docs'}
}

memorize() { rura add $dirs/$1 $1 >/dev/null }

memorize_removed() { mkdir $dirs/$1; memorize $1; rmdir $dirs/$1 }

target() { readlink $RURA_MEMORY_DIR/@$1 }

error_of() { "$@" 2>&1 >/dev/null | head -1 }

fresh
memorize work
assert_eq 'add links the name to the directory' $dirs/work "$(target work)"
(cd $dirs && rura add work relative >/dev/null)
assert_eq 'add resolves a relative directory' $dirs/work "$(target relative)"
assert_eq 'add refuses an existing name' 'Error: Memory @work already exists' "$(error_of rura add $dirs/work work)"
assert_eq 'add refuses a missing directory' "Error: Directory not found: $dirs/nope" "$(error_of rura add $dirs/nope nope)"
assert_eq 'add requires a name' 'Error: Both directory and memory name are required' "$(error_of rura add $dirs/work)"
for name in a/b @x . ..; do
  assert_eq "add refuses the name ${(q-)name}" "Error: Invalid memory name: $name" "$(error_of rura add $dirs/work $name)"
done

fresh
memorize work
memorize_removed gone
rura @work
assert_eq 'jump changes the directory' $dirs/work $PWD
cd $tmp
assert_eq 'jump to an unknown name fails' 'Error: No memory of @nope' "$(error_of rura @nope)"
assert_eq 'jump to a removed directory fails' "Error: The location for memory @gone no longer exists: $dirs/gone" "$(error_of rura @gone)"

fresh
assert_eq 'list with no memories' 'No memories found.' "$(rura list)"
memorize work
memorize 'my docs'
memorize_removed gone
assert_eq 'list marks removed directories' \
" ✖ @gone        -> $dirs/gone
   @my docs     -> $dirs/my docs
   @work        -> $dirs/work" "$(rura list)"

fresh
memorize work
rura delete work <<< n >/dev/null
assert_eq 'delete keeps the memory unless confirmed' $dirs/work "$(target work)"
rura delete work <<< y >/dev/null
assert_eq 'delete forgets the memory when confirmed' '' "$(target work)"
assert_eq 'delete of an unknown name fails' 'Error: No memory of @nope' "$(error_of rura delete nope)"

fresh
memorize work
memorize_removed gone
rura prune <<< y >/dev/null
assert_eq 'prune forgets a removed directory' '' "$(target gone)"
assert_eq 'prune keeps a live directory' $dirs/work "$(target work)"
assert_eq 'prune reports nothing to do' 'No broken memories found.' "$(rura prune)"

assert_eq 'version prints the version' "rura version $RURA_VERSION" "$(rura version)"
assert_eq 'help prints the usage' '⚡ Rura - Memorize and jump to directories.' "$(rura help | head -1)"
assert_eq 'unknown command fails' 'Error: Unknown command: nope' "$(error_of rura nope)"

(( failures )) && { print "\n$failures failure(s)"; exit 1 }
print "\nall passed"
