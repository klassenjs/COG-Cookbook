#!/bin/bash
set -euo pipefail

SRC=$1
shift

QUAL=75
#QUAL=90

RESAMPLE=CUBIC

ulimit -n 8192 -v $(( 64 * 1024 * 1024 ))
export GDAL_CACHEMAX=8192
export GDAL_MAX_DATASET_POOL_SIZE=4000
export GDAL_NUM_THREADS=16

gdal_translate --version

gdal_translate -of COG \
               -co COMPRESS=JPEG \
               -co QUALITY=${QUAL} \
               -co BIGTIFF=YES \
               -co RESAMPLING=${RESAMPLE} \
               -co STATISTICS=NO \
               -co OVERVIEWS=IGNORE_EXISTING \
               $* \
               "$SRC" \
               "$SRC".${RESAMPLE}.${QUAL}.cog

gdal_translate -of COG \
               -co COMPRESS=JPEG \
               -co QUALITY=${QUAL} \
               -co BIGTIFF=YES \
               -co RESAMPLING=${RESAMPLE} \
               -co STATISTICS=NO \
               -co OVERVIEWS=IGNORE_EXISTING \
               -co TILING_SCHEME=GoogleMapsCompatible -co ZOOM_LEVEL_STRATEGY=UPPER -co BLOCKSIZE=512 \
               $* \
               "$SRC" \
               "$SRC".${RESAMPLE}.${QUAL}.3857.cog

# JPEG QUALITY=75 (default) vs QUALITY=90
#
# Some source data (Dakota Co TIFFs) comes as JPEG QUALITY=90.
# +--------------------+------+-------+------+-------+-------+
# |                    |              |   EPSG:3857  |       |
# +--------------------+------+-------+------+-------+-------+
# |                    | Q=75 |  Q=90 | Q=75 |  Q=90 | MrSID |
# |--------------------+------+-------+------+-------+-------|
# | Anoka County Sp24  | 17.5 |  28.8 | 31.0 |  49.7 |  11.3 |
# | Dakota County Sp24 | 19.2 |  34.7 | 36.4 |  65.8 | (6.4) |
# | Dakota County F24  | 22.9 |  38.1 | 40.7 |  65.8 |       |
# | Ramsey 2017        |  9.5 |  16.6 | 26.5 |  43.8 |   8.5 |
# | Ramsey 2024        | 22.5 |  37.5 | 39.4 |  64.3 |  14.9 |
# |--------------------+------+-------+------+-------|-------|
# |                    | 91.6 | 155.7 | 174. | 289.4 |       |
# #+TBLFM: @7$2=vsum(@II..III)::@7$3=vsum(@I..II)::@7$4=vsum(@I..II)::@7$5=vsum(@I..II)
#
# The difference in file size is relatively unimportant for storage costs,
# however, it also impacts download bandwidth and time.  Reducing costs and
# response time (especially over slower connections) could be significant.
# Q=75 is about 60% of the size of Q=90.

# Prefer native coordinate system (less artifacts), but some (mostly web
# browser library) clients can't handle on-the-fly reprojection and need
# EPSG:3857.  Also, some clients can handle UTM, but not local (county)
# coordinates.
#
# Question: Can the 3857 file sizes be reduced?
#           Is ZOOM_LEVEL_STRATEGY=UPPER wise?
#           Can tolerate not full native resoution (6.1in -> 12in) in 3857?

# Question: Should we build with -tap (requires gdalwarp)?
# Related: For 3857 how many levels should be tile aligned (ALIGNED_LEVELS)?

# Resample Algorithm Selection:
#   CUBIC: default - and apparently for good reason.
#          I think this might be more mathematically correct for
#          power images (gamma=2.0).
#   LANCZOS: visually similar to CUBIC, but more noise/clipping
#            near image 'defects'.  IIRC this is assuming gamma=1.0
#            to be mathematically correct.
#   AVERAGE: slightly smaller files, some visual loss of detail

# Building a mosaic:
#  gdaltindex -of GPKG DakotaCounty_MN_Nearmap_Sp24.gti.gpkg DakotaCounty_MN_Nearmap_Sp24/D*.tif
#  gdalbuildvrt DakotaCounty_MN_Nearmap_Sp24.vrt DakotaCounty_MN_Nearmap_Sp24/D*.tif
#
# Dataset specific notes:
#   RamseyCo/Ramsey2024_Certifies_UTM15N needs `-a_srs EPSG:26915`
