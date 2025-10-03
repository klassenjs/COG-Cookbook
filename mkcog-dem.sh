#!/bin/bash
set -euo pipefail

ulimit -n 8192 -v $(( 64 * 1024 * 1024 ))
export GDAL_CACHEMAX=8192
export GDAL_MAX_DATASET_POOL_SIZE=4000
export GDAL_NUM_THREADS=16

gdal_translate --version

gdalwarp       -of COG \
               -co COMPRESS=LERC_ZSTD \
               -co MAX_Z_ERROR=0.005 \
               -co LEVEL=22 \
               -co BIGTIFF=YES \
               -co OVERVIEWS=IGNORE_EXISTING \
               $* \

# Notes:
# time: 17:44:41 for MN21.gti.gpkg.  Still has white gaps.
# Creates 1.3 TiB temp warped file (LZW) + 520 GiB ovr (ZSTD)
# before making 515 GiB COG (LERC_ZSTD). gdal_translate doesn't
# create the 1.3 TiB file.

# Better to match projections of sources than let reproject on the fly.

# Compression algorithm selection for DEMs
#
# For MN 2011 LSR DEM:
#   COMPRESS=ZSTD LEVEL=22 PREDICTOR=YES -> 50GiB
#   COMPRESS=LERC MAX_Z_ERROR=0.01 -> 27GiB
#   COMPRESS=LERC_ZSTD MAX_Z_ERROR=0.01 LEVEL=22 PREDICTOR=YES -> 25GiB

# MAX_Z_ERROR Selection for MN 2020 Lidar
#
# For MN_SEDriftless_1_2021:
#   0.01  10.4GiB but adds artifacts to hillshade (Z=10x)
#   1/128 11.5GiB adds minor artifacts to hillshade (Z=10x)
#   0.005 13.8GiB no noticable artifacts to hillshade (Z=10x) or profile
#   exact 25.7GiB
#
# Source data appears to be rounded to 1cm, but looks like it has
# it's own aliasing artifacts.  A second round of rounding seems to
# magnify these artifacts.  This dataset probably needs something like
# a 5mm dither added to clean these up.

#
# VRT can't reasonably handle mosaics of 10000s of images. The
# GeoTIFF Tile Index (GTI) driver can.
#
# Building GTIs:
# module load gdal sqlite-antacid
# for i in \
# 	MN_BeckerCounty_2021_D21 \
# 	MN_CentralMissRiver_B22 \
# 	MN_DouglasCounty_A22 \
# 	MN_GoodhueCounty_2020_A20 \
# 	MN_LakeCounty_2018_C20 \
# 	MN_LakeSuperior_2021_B21 \
# 	MN_MissouriRiverBigSioux_2021_B21 \
# 	MN_RainyLake_2020_B20 \
# 	MN_RiverEast_B23 \
# 	MN_RiverWest_B23 \
# 	MN_SE_Driftless_2021_B21 \
# 	MN_UpperMissRiver_B22
# do
# 	find $ROCKYWEBDIR/vdelivery/Datasets/Staged/Elevation/OPR/Projects/$i \
# 		 -type f -name '*.tif' \
# 		 -exec gdaltindex -of GPKG $i.gti.gpkg '{}' +
# done

# Dataset Notes:
#  MN_GoodhueCounty_2020_A20 is in MN_Goodhue_Feet
