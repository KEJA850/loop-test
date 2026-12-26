# Führt eine Prüfung gegen den echten Kern aus Swift aus: bash swift.sh t1-stoerungen.mjs [Fall]
# Zuerst `bash swift.sh bauen`: baut ihn aus bau/kern in einen eigenen Ordner in Ubuntu. BAU nennt einen anderen, UBUNTU eine andere Installation
hier="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"; dort="/mnt/$(echo "$hier" | cut -c1 | tr 'A-Z' 'a-z')$(echo "$hier" | cut -c3-)"
BAU="${BAU:-/root/kern-bau-seite}"
export MSYS_NO_PATHCONV=1 KERN="[\"wsl\",\"-d\",\"${UBUNTU:-Ubuntu-24.04}\",\"--\",\"python3\",\"-B\",\"-X\",\"utf8\",\"$dort/kern_ersatz.py\",\"--swift\",\"--bau=$BAU\"]"
if [ "$1" = bauen ]; then exec wsl -d "${UBUNTU:-Ubuntu-24.04}" -- nice -n 19 python3 -B -X utf8 "$dort/kern_ersatz.py" --swift "--bau=$BAU" --bauen; fi
exec node "$hier/$1" "${@:2}"
