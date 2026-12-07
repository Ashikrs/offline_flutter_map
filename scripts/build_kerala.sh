#!/usr/bin/env bash
set -euo pipefail
# Prerequisites: curl, osmium-tool, Java, planetiler.jar in current directory.
# Supply exact Kerala polygon as 'kerala.geojson' to clip to state boundary.
# Otherwise this lab starter extracts a bounding rectangle (includes some
# neighbouring-state data; NOT a strict Kerala-only administrative clip).
mkdir -p work ../backend/maps
curl -L --fail --retry 3 --continue-at - \
  'https://download.geofabrik.de/asia/india/southern-zone-latest.osm.pbf' \
  -o work/southern-zone.osm.pbf
if [[ -f kerala.geojson ]]; then
  osmium extract -p kerala.geojson -s complete_ways \
    -o work/kerala.osm.pbf --overwrite work/southern-zone.osm.pbf
else
  echo 'WARNING: Using rectangular Kerala region for lab test; provide kerala.geojson for precise state polygon.'
  osmium extract -b 74.75,8.1,77.65,12.95 -s complete_ways \
    -o work/kerala.osm.pbf --overwrite work/southern-zone.osm.pbf
fi
java -Xmx6g -jar planetiler.jar \
  --osm-path=work/kerala.osm.pbf \
  --output=../backend/maps/kerala.mbtiles \
  --maxzoom=14 --download --force
ls -lh ../backend/maps/kerala.mbtiles
