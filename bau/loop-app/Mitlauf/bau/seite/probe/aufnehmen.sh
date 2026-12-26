# Nimmt Klickwege am PC auf: bash aufnehmen.sh <Ordner für die Aufnahmen> [Rundenbeweise …, ab mitlauf-design/tests]
hier="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"; ziel="$1"; shift; mkdir -p "$ziel"
export AUFNAHME_JS="$hier/pc-aufnahme.js" ABSTAND=60 GLEICHZEITIG=1; cd "$hier/../../../mitlauf-design/tests" || exit 1
if [ $# -eq 0 ]; then for t in wege neues; do AUFNAHME="$ziel/$t.json" nice -n 19 node alle.mjs ../vorlage.html $t; done; fi
for f in "$@"; do AUFNAHME="$ziel/$(echo "$f" | tr '/' '_' | sed 's/\.mjs$//').json" nice -n 19 timeout 50 node "$f" > /dev/null || echo "rot: $f"; done
