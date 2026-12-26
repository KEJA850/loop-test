#!/bin/bash
# In Ubuntu, als root, nach lauf.sh: Loops Durchgaenge auf eine wirklich volle Platte schreiben. Legt dafuer eine mit 64 KB im Arbeitsspeicher an.
set -u
hier=$(mktemp -d)
mount -t tmpfs -o size=64k tmpfs "$hier" || exit 1
trap 'umount "$hier"' EXIT
cd /root/loop1-bau && LOOP_VOLLE_PLATTE="$hier" nice -n 19 swift test --skip-build --filter MitschriftTests/testWirklichVoll
