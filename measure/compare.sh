#!/usr/bin/env bash
# Compares every table of two databases, row by row, by a sum over all rows.  compare.sh live database-a database-b
set -euo pipefail
system=$1 one=$2 other=$3
psql="$(cd "$(dirname "$0")/../systems" && pwd)/psql.sh"
sums="select format('select %L || '' '' || count(*) || '' rows, sum '' || coalesce(sum(hashtextextended(t::text, 0)), 0) from %I.%I t;', schemaname || '.' || tablename, schemaname, tablename)
      from pg_tables where schemaname not in ('pg_catalog', 'information_schema') order by 1"
of() { DATABASE=$1 "$psql" "$system" "$sums" | DATABASE=$1 "$psql" "$system"; }
of "$one" >/tmp/one
of "$other" >/tmp/other
echo "$(wc -l </tmp/one) tables, $(awk '{sum += $2} END {printf "%'"'"'d", sum}' /tmp/one) rows in $one"
if diff /tmp/one /tmp/other; then echo "$other has exactly the same."; else echo "$other is different."; exit 1; fi
