#!/bin/bash
set -euo pipefail

# Script to make a hillshade COG from a DEM COG
# Create a separate hillshade for each overview level of the DEM
# and then merge back into a single COG.  This produces better results
# than making a full-resolution hillshade and then making overviews from
# that.
#
# The hillshade COG will match the DEM cog in image size, position, and overviews.
#
# This is mainly useful for weaker (web) clients that can't compute a hillshade
# on their own.  Thus, generally want to start from a EPSG:3857 DEM.

module load gdal/3.11

ulimit -n 8192 -v $(( 64 * 1024 * 1024 ))
export GDAL_CACHEMAX=8192
export GDAL_MAX_DATASET_POOL_SIZE=4000
export GDAL_NUM_THREADS=16

SRC="$1"

# Get the number of overviews in the source COG
# Subtract 1 because overview indexes are 0 based
max_overview_idx=$(gdalinfo -json "${SRC}" | jq '.bands[0].overviews | length - 1')

for i in $(seq -f %02.0f $max_overview_idx -1 0); do
  if [ ! -f DEM_hs_$i.tif ] ; then
    (
    		# Create a VRT of just this overview level:
		gdalwarp -of VRT -ovr ${i##0} "${SRC}" DEM_$i.vrt
		# Create a hillshade of this overview level (from the VRT):
		# Also useful for generating different hillshade types (-igor), TRI, or TPI
		gdaldem hillshade -z 4 DEM_$i.vrt DEM_hs_$i.tmp.tif
		rm DEM_$i.vrt
  	mv DEM_hs_$i.tmp.tif DEM_hs_$i.tif
    ) &
  fi
done
if [ ! -f DEM_hs_full.tif ] ; then
	gdaldem hillshade -z 4 $SRC DEM_hs_full.tmp.tif
	mv DEM_hs_full.tmp.tif DEM_hs_full.tif
fi
wait

# Create VRT that merges hillshade resolutions into one dataset with overviews
# Make the base VRT and then add <Overview> sections for each overview at the end
# of the VRTRasterBand.
gdalbuildvrt out_hs.vrt DEM_hs_full.tif
for i in $(seq -f %02.0f 0 1 $max_overview_idx) ; do
	ex out_hs.vrt <<EOF
/<\\/VRTRasterBand>/i
    <Overview><SourceBand>1</SourceBand><SourceFilename relativeToVRT="1">DEM_hs_${i}.tif</SourceFilename></Overview>
.
w
EOF
done

# Create output COG from VRT
gdal_translate -of COG \
               -a_nodata none \
               -co COMPRESS=JPEG \
               -co QUALITY=75 \
               -co BIGTIFF=YES \
               -co OVERVIEWS=FORCE_USE_EXISTING \
               -co TILING_SCHEME=GoogleMapsCompatible -co ZOOM_LEVEL_STRATEGY=UPPER \
               out_hs.vrt \
               out_hs.cog

