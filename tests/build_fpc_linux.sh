#!/bin/sh
# Build the event-order tests with FPC >= 3.3.1 on Linux x86-64.
# Needs libnodepas.so (see nodepasLib/build.sh; or: gcc -shared -fPIC nodepasLib/nodepaslib.c
# nodepasLib/http_parser.c -luv -lssl -lcrypto -o libnodepas.so) in $NPLIB.
set -e
FPC=${FPC:-fpc}
NPLIB=${NPLIB:-/usr/local/lib}
cd "$(dirname "$0")"
mkdir -p units
for t in event_order1 event_order2 uncaught_exceptions cross_thread_post unhandled_rejection promise_chain_reject promise_all_race; do
  $FPC -n -O2 -Mdelphiunicode -dLINUX64 -Fu../source -Fi../source -FUunits -Fl"$NPLIB" \
       -k-luv -k-lssl -k-lcrypto -k-rpath="$NPLIB" $t.dpr
done
