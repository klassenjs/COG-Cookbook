#!/bin/bash

# Going directly from the source files to the statewide mosaic hangs.
# I'm not sure why, but there appears to be issues in the source files
# where SRS information and resolution needs to be normalized first anyway.

# find ${ROCKYWEBDIR}/vdelivery/Datasets/Staged/Elevation/OPR/Projects -type f -name '*.tif' -exec gdaltindex -of GPKG -t_srs EPSG:6344+5703 MN_2021.gti.gpkg '{}' +

# To correct for these inconsistencies and work around the hang, make COGs
# of each lidar-acquisition-blocks (LAB) first and then combine those
# COGs into the statewide mosaic.

# Inconsistencies in the source data:
#
# Spatial Reference Systems:

# MN_GoodhueCounty_2020_A20
#    NAD_1983_HARN_Adj_MN_Goodhue_Feet + NAVD88 height - Geoid12B (US Feet)
#    1 ft resolution

# MN_LakeCounty_2018_C20
#    NAD83(2011) / UTM zone 15N
#    0.3 m resolution

# MN_CentralMissRiver_B22
# MN_MissouriRiverBigSioux_2021_B21
# MN_SE_Driftless_2021_B21
#    6344+5703 NAD83(2011) / UTM zone 15N + NAVD88 height
#    0.5 m resolution

# MN_LakeSuperior_2021_B21
# MN_RainyLake_2020_B20
# MN_RiverEast_B23.gti
#    6344+5703 NAD83(2011) / UTM zone 15N + NAVD88 height - Geoid18 (m)
#    0.5 m resolution

# MN_BeckerCounty_2021_D21
# MN_RiverWest_B23
# MN_UpperMissRiver_B22
#    6344+5703 NAD83(2011) / UTM zone 15N + NAVD88 height - US Geoid Model of 2018
#    0.5 m resolution

# MN_DouglasCounty_A22
#    6344+5703 NAD83(2011) / UTM zone 15N + NAVD88 height - Geoid18 (Meters)
#    0.5 m resolution

# MN_RedRiver_D23
#    _2 is in UTM14 (coordinates and metadata), _3 is in UTM15

# Except for GoodhueCounty and RedRiver_2, all appear to actually be in the same
# SRS, but the different representations makes GDAL less happy when building
# the statewide mosaic.  Use -t_srs to normalize.  LakeCounty also needs -s_srs
# because the data is in NAVD88, but that is not specified by the SRS, this
# would cause an incorrect transformation from NAD83 ellipsoidal height to
# NAVD88.


# Many of the source files claim they are COGs but were edited after
# generation and de-cogified.  This doesn't matter for our use, but would
# cause issues using the COGs in place.  Although, the large number of COGs
# (3041 to 42923 in each LAB, 204990 total) is a bigger impediment to them
# being directly useful).

# Source data directory (mirror subset of https://rockyweb.usgs.gov/vdelivery/Datasets/Staged/Elevation/OPR/Projects/)
ROCKYWEBDIR=$1

# Working directory on a separate filesystem to reduce disk contention
WORKDIR=/scratch/OPR_COG

# GDAL temporary files location (needs 2+TB free for final mkcog-dem step).
export CPL_TMPDIR=/scratch

# Make sure using the latest GDAL. GDAL 3.9+ is needed for GTI and
# 3.11 is significantly faster across multiple threads.

# SQLite-antacid is a custom patched version of sqlite that disables the
# safeties that allow multiple programs to access a file a the same time
# and that prevent corruption in case of a crash.  This makes writing the
# GPKG files much faster, and if writing was interrupted, it would need to
# start from scratch anyway.
module load gdal/3.11

### Building GTIs for each collect:
for i in \
	MN_BeckerCounty_2021_D21 \
	MN_CentralMissRiver_B22 \
	MN_DouglasCounty_A22 \
	MN_GoodhueCounty_2020_A20 \
	MN_LakeCounty_2018_C20 \
	MN_LakeSuperior_2021_B21 \
	MN_MissouriRiverBigSioux_2021_B21 \
	MN_RainyLake_2020_B20 \
	MN_RedRiver_D23 \
	MN_RiverEast_B23 \
	MN_RiverWest_B23 \
	MN_SE_Driftless_2021_B21 \
	MN_UpperMissRiver_B22
do
	echo Indexing $i
	find ${ROCKYWEBDIR}/vdelivery/Datasets/Staged/Elevation/OPR/Projects/$i \
		 -type f -name '*.tif' \
		 -exec gdaltindex -t_srs EPSG:6344+5703 -of GPKG $i.gti.gpkg '{}' +
done
mv *.gti.gpkg ${WORKDIR}

### Normalize datasets into same coordinate system and resolution
OPTS="-t_srs EPSG:6344+5703 -tr 0.5 0.5 -r cubic"
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_BeckerCounty_2021_D21.gti.gpkg MN_BeckerCounty_2021_D21.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_CentralMissRiver_B22.gti.gpkg MN_CentralMissRiver_B22.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_DouglasCounty_A22.gti.gpkg MN_DouglasCounty_A22.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_GoodhueCounty_2020_A20.gti.gpkg MN_GoodhueCounty_2020_A20.gti.gpkg.cog
./mkcog-dem.sh -s_srs EPSG:6344+5703 ${OPTS} "${WORKDIR}"/MN_LakeCounty_2018_C20.gti.gpkg EPSG:6344+5703 MN_LakeCounty_2018_C20.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_LakeSuperior_2021_B21.gti.gpkg MN_LakeSuperior_2021_B21.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_MissouriRiverBigSioux_2021_B21.gti.gpkg MN_MissouriRiverBigSioux_2021_B21.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_RainyLake_2020_B20.gti.gpkg MN_RainyLake_2020_B20.gti.gpkg.cog
./mkcog-dem.sh -s_srs EPSG:6344+5703 ${OPTS} "${WORKDIR}"/MN_RedRiver_D23.gti.gpkg MN_RedRiver_D23.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_RiverEast_B23.gti.gpkg MN_RiverEast_B23.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_RiverWest_B23.gti.gpkg MN_RiverWest_B23.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_SE_Driftless_2021_B21.gti.gpkg MN_SE_Driftless_2021_B21.gti.gpkg.cog
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_UpperMissRiver_B22.gti.gpkg MN_UpperMissRiver_B22.gti.gpkg.cog
mv MN_*.gpkg.cog "${WORKDIR}"

### Build Statewide mosaic from normalized regional (LAB) COGs:
./mkcog-dem.sh ${OPTS} "${WORKDIR}"/MN_*.cog MN21.cog

### Build 3857 COG from UTM version
#./mkcog-dem.sh ${OPTS} \
#	-co TILING_SCHEME=GoogleMapsCompatible -co ZOOM_LEVEL_STRATEGY=UPPER -co BLOCKSIZE=512 \
#	MN21.cog \
#	"${CPL_TMPDIR}"/MN21.3857.cog
