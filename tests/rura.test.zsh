#!/usr/bin/env zsh

local tmp=$(mktemp -d)
trap 'rm -rf $tmp' EXIT
export RURA_MEMORY_DIR=$tmp/memories
source ${0:A:h:h}/rura.plugin.zsh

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

reset_memories() { rm -rf $RURA_MEMORY_DIR; mkdir -p $RURA_MEMORY_DIR }

mkdir -p $tmp/work $tmp/'my docs' $tmp/gone

[[ -d $RURA_MEMORY_DIR ]]; assert_eq 'loading creates the memory dir' 0 $?

reset_memories
rura add $tmp/work work >/dev/null; assert_eq 'add succeeds' 0 $?
assert_eq 'add links to the absolute path' ${tmp:A}/work "$(readlink $RURA_MEMORY_DIR/@work)"
(cd $tmp && rura add work rel >/dev/null)
assert_eq 'add resolves a relative directory' ${tmp:A}/work "$(readlink $RURA_MEMORY_DIR/@rel)"
rura add $tmp/work work 2>/dev/null; assert_eq 'add refuses an existing name' 1 $?
rura add $tmp/missing x 2>/dev/null; assert_eq 'add refuses a missing directory' 1 $?
rura add $tmp/work 2>/dev/null; assert_eq 'add requires a name' 1 $?
for name in a/b @x . ..; do
  assert_eq "add refuses the name ${(q-)name}" "Error: Invalid memory name: $name" "$(rura add $tmp/work $name 2>&1 | head -1)"
done

local start=$PWD
rura @work; assert_eq 'jump succeeds' 0 $?
assert_eq 'jump changes the directory' ${tmp:A}/work ${PWD:A}
cd $start
rura @nope 2>/dev/null; assert_eq 'jump to an unknown memory fails' 1 $?
rura add $tmp/gone gone >/dev/null; rmdir $tmp/gone
rura @gone 2>/dev/null; assert_eq 'jump to a removed directory fails' 1 $?
assert_eq 'jump to a removed directory stays put' $start $PWD

reset_memories
rura add $tmp/'my docs' 'my docs' >/dev/null
local -a memories
_rura_get_memories
assert_eq 'a name with spaces is one memory' 'my docs' "${(j:|:)memories}"
[[ $(rura list) == '   @my docs'*"-> ${tmp:A}/my docs" ]]; assert_eq 'list shows the memory' 0 $?
mkdir $tmp/gone; rura add $tmp/gone gone >/dev/null; rmdir $tmp/gone
[[ $(rura list) == *' ✖ @gone'* ]]; assert_eq 'list marks a removed directory' 0 $?

rura delete 'my docs' <<< n >/dev/null
[[ -L $RURA_MEMORY_DIR/'@my docs' ]]; assert_eq 'delete keeps the memory unless confirmed' 0 $?
rura delete 'my docs' <<< y >/dev/null
[[ -L $RURA_MEMORY_DIR/'@my docs' ]]; assert_eq 'delete forgets the memory when confirmed' 1 $?
rura delete nope 2>/dev/null; assert_eq 'delete of an unknown memory fails' 1 $?

reset_memories
mkdir $tmp/gone
rura add $tmp/work work >/dev/null; rura add $tmp/gone gone >/dev/null; rmdir $tmp/gone
rura prune <<< y >/dev/null
[[ -L $RURA_MEMORY_DIR/@gone ]]; assert_eq 'prune forgets a removed directory' 1 $?
[[ -L $RURA_MEMORY_DIR/@work ]]; assert_eq 'prune keeps a live directory' 0 $?
assert_eq 'prune reports nothing to do' 'No broken memories found.' "$(rura prune)"

reset_memories
assert_eq 'list with no memories' 'No memories found.' "$(rura list)"
assert_eq 'version prints the version' "rura version $RURA_VERSION" "$(rura version)"
rura help >/dev/null; assert_eq 'help succeeds' 0 $?
rura nope >/dev/null 2>&1; assert_eq 'unknown command fails' 1 $?

(( failures )) && { print "\n$failures failure(s)"; exit 1 }
print "\nall passed"
