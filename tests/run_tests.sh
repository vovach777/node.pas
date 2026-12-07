#!/bin/sh
# Build and run all node.pas tests with FPC >= 3.3.1 on Linux x86-64.
#   FPC=...  compiler (default: fpc)          NPLIB=... dir with libnodepas.so
# libnodepas.so: see nodepasLib/build.sh, or
#   gcc -shared -fPIC nodepasLib/nodepaslib.c nodepasLib/http_parser.c -luv -lssl -lcrypto -o libnodepas.so
# Exit code: number of failed tests.
FPC=${FPC:-fpc}
NPLIB=${NPLIB:-/usr/local/lib}
cd "$(dirname "$0")" || exit 1
mkdir -p units
fail=0

build() {
  $FPC -n -O2 -Mdelphiunicode -dLINUX64 -Fu../source -Fi../source -FUunits -Fl"$NPLIB" \
       -k-luv -k-lssl -k-lcrypto -k-rpath="$NPLIB" "$1.dpr" > "units/$1.build.log" 2>&1
}
ok()  { echo "PASS  $1"; }
bad() { echo "FAIL  $1  $2"; fail=$((fail + 1)); }

# 1. self-checking tests (np.testing): exit code 0 = pass
for t in test_timers test_promise test_events test_value test_fs test_tcp test_callbacks test_server_shutdown test_thread test_terminate_thread; do
  if ! build $t; then bad $t "(build, see tests/units/$t.build.log)"; continue; fi
  out=$(timeout 30 ./$t 2>&1); rc=$?
  if [ $rc -eq 0 ]; then ok "$t  ${out##*: }"; else bad $t; echo "$out" | sed 's/^/      /'; fi
done

# 2. output tests: compare with the expected text (same as Node.js 22)
check_out() {  # name expected-output [args]
  t=$1; exp=$2; shift 2
  out=$(timeout 30 ./$t "$@" 2>&1 | tr '\n' '|')
  if [ "$out" = "$exp" ]; then ok "$t $*"; else bad "$t $*"; echo "      expected: $exp"; echo "      got     : $out"; fi
}
for t in event_order1 event_order2 uncaught_exceptions cross_thread_post unhandled_rejection promise_chain_reject promise_all_race; do
  build $t || bad $t "(build, see tests/units/$t.build.log)"
done
# setTimeout 0 vs setImmediate order is not fixed in Node either: accept both
o=$(timeout 30 ./event_order1 2>&1 | tr '\n' '|')
case "$o" in
  "1 sync|2 nextTick|3 promise.then|4 nextTick from inside then|5 setTimeout 0|6 setImmediate|"|\
  "1 sync|2 nextTick|3 promise.then|4 nextTick from inside then|6 setImmediate|5 setTimeout 0|") ok event_order1 ;;
  *) bad event_order1; echo "      got: $o" ;;
esac
check_out event_order2 't1 n1 p1 t2 p2 p2b |'
check_out uncaught_exceptions 'Uncaught exception: Exception: boom in nextTick|loop keeps going|Uncaught exception: Exception: boom in microtask|then-exception -> rejected promise, caught|Uncaught exception: Exception: boom in setImmediate|done|'
check_out cross_thread_post 'main.NextTick from worker -> ran on loop|main.queueMicrotask from worker -> ran on loop|main.setImmediate from worker -> ran on loop|worker joined|loop exited|'
check_out promise_chain_reject 'start|h1|h1 returned|caught x|end|'
check_out promise_all_race 'race: fast|all rejected: boom|all: ["a","b",42]|'
check_out unhandled_rejection 'Unhandled promise rejection: A: new+ko, no handler|after LoopHere, exit code 1|'
check_out unhandled_rejection 'Unhandled promise rejection: from chain|after LoopHere, exit code 1|' chain
check_out unhandled_rejection 'C caught|D caught in setTimeout 0|timer 50ms still runs|after LoopHere, exit code 0|' handled

echo "failed: $fail"
exit $fail
