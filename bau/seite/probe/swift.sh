# Führt eine Prüfung gegen den echten Kern aus Swift aus: bash swift.sh t1-stoerungen.mjs [Fall]
# Vorher baut ihn der Swift-Helfer in Ubuntu (bau/kern: python3 anschluss.py bauen). UBUNTU nennt eine andere Installation
hier="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"; dort="/mnt/$(echo "$hier" | cut -c1 | tr 'A-Z' 'a-z')$(echo "$hier" | cut -c3-)"
export MSYS_NO_PATHCONV=1 KERN="[\"wsl\",\"-d\",\"${UBUNTU:-Ubuntu-24.04}\",\"--\",\"python3\",\"-B\",\"-X\",\"utf8\",\"$dort/kern_ersatz.py\",\"--swift\"]"
exec node "$hier/$1" "${@:2}"
