#!/bin/bash

set -euo pipefail

function build() {
	collection_path=$1
	collection_id=$2
	collection_url=$3
	for i in $(find $collection_path -type f -name *.tif) ; do
		echo $i
		if [[ -f stac/${i%%.tif}.json ]] ; then
			echo "... already exists, skipping."
			continue
		fi
		mkdir -p stac/$(dirname $i)
		podman run --rm \
			   -v /scratch/opendata/sharedgeo-open-data:/data:ro \
			   rio-stac:latest \
			   /venv/bin/rio stac \
			   --asset-href="/$i" \
			   --asset-mediatype=COG \
			   --collection=$collection_id \
			   --collection-url=$collection_url \
			   --densify-geom=5 \
			   /data/$i \
			| jq > stac/${i%%.tif}.json
	done
}

cd sharedgeo-open-data

build elevation/dem elevation-dem https://sharedgeo-open-data.s3.us-east-2.amazonaws.com/stac/elevation/dem.json
build elevation/hillshade_3857 elevation-hillshade-3857 https://sharedgeo-open-data.s3.us-east-2.amazonaws.com/stac/elevation/hillshade_3857.json
#build elevation/pointcloud elevation-pointcloud https://sharedgeo-open-data.s3.us-east-2.amazonaws.com/stac/elevation/pointcloud.json

build imagery/mosaic imagery-mosaic https://sharedgeo-open-data.s3.us-east-2.amazonaws.com/stac/imagery/mosaic.json
build imagery/mosaic_3857 imagery-mosaic-3857 https://sharedgeo-open-data.s3.us-east-2.amazonaws.com/stac/imagery/mosaic_3857.json
