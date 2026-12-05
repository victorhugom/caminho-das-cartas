#!/bin/bash
# TEMPORARY: envsheet.sh <env> <out.png> <variant...>   rows = variants, columns = vignettes
env=$1; out=$2; shift 2
R=/d/Dev/Gamedev/_tools/omdc-runs
case $env in lobby) snaps="door combat center";; main) snaps="key door1 boss switch";; *) snaps="exit key switch";; esac
args=(); n=0; for s in $snaps; do n=$((n+1)); done
for v in "$@"; do for s in $snaps; do args+=("$v-$s=$R/m2v_${env}_$v/$v/snapshots/$s.png"); done; done
python -I "$(dirname "$0")/sheet.py" "$out" "${args[@]}" --cols=$n --w=${W:-620}
