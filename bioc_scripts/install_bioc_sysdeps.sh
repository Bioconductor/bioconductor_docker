#!/bin/bash
set -e

BIOC_VERSION=${1:-"3.21"}

# This is to avoid the error
# 'debconf: unable to initialize frontend: Dialog'
export DEBIAN_FRONTEND=noninteractive

## Update apt-get
apt-get update

apt-get install -y --no-install-recommends apt-utils

## Basic Deps
apt-get install -y --no-install-recommends \
	gdb \
	libxml2-dev \
	python3-pip \
	libz-dev \
	liblzma-dev \
	libbz2-dev \
	libpng-dev \
	libgit2-dev

## sys deps from bioc_full
apt-get install -y --no-install-recommends \
	pkg-config \
	fortran77-compiler \
	byacc \
	automake \
	curl \
	cmake

## This section installs libraries
apt-get install -y --no-install-recommends \
	libpcre2-dev \
	libnetcdf-dev \
	libhdf5-serial-dev \
	libfftw3-dev \
	libopenbabel-dev \
	libopenmpi-dev \
	libxt-dev \
	libudunits2-dev \
	libgeos-dev \
	libproj-dev \
	libcairo2-dev \
	libtiff5-dev \
	libreadline-dev \
	libgsl0-dev \
	libgslcblas0 \
	libgtk2.0-dev \
	libgl1-mesa-dev \
	libglu1-mesa-dev \
	libgmp3-dev \
	libhdf5-dev \
	libncurses-dev \
	libxpm-dev \
	liblapack-dev \
	libv8-dev \
	libgtkmm-2.4-dev \
	libmpfr-dev \
	libmodule-build-perl \
	libapparmor-dev \
	libprotoc-dev \
	librdf0-dev \
	libmagick++-dev \
	libsasl2-dev \
	libsecret-1-dev \
	libpoppler-cpp-dev \
	libprotobuf-dev \
	libpq-dev \
	libarchive-dev \
	coinor-libcgl-dev \
	coinor-libsymphony-dev \
	coinor-libsymphony-doc \
	libpoppler-glib-dev

## software - perl extentions and modules
apt-get install -y --no-install-recommends \
	libperl-dev \
	libarchive-extract-perl \
	libfile-copy-recursive-perl \
	libcgi-pm-perl \
	libdbi-perl \
	libdbd-mysql-perl \
	libxml-simple-perl

## new libs
apt-get install -y --no-install-recommends \
	libglpk-dev \
	libeigen3-dev \
 	liblz4-dev

## Databases and other software
apt-get install -y --no-install-recommends \
	sqlite3 \
	openmpi-bin \
	mpi-default-bin \
	openmpi-common \
	openmpi-doc \
	tcl8.6-dev \
	tk-dev \
	default-jdk \
	imagemagick \
	tabix \
	graphviz \
	protobuf-compiler \
	jags \
	libhiredis-dev

## Additional resources
apt-get install -y --no-install-recommends \
	xfonts-100dpi \
	xfonts-75dpi \
	biber \
	libsbml5-dev \
	libzmq3-dev \
	python3-dev \
	python3-venv

## More additional resources
## libavfilter-dev - <infinityFlow, host of other packages>
## mono-runtime - <rawrr, MsBackendRawFileReader>
## libfuse-dev - <Travel>
## ocl-icd-opencl-dev - <gpuMagic> - but machine needs to be a GPU--otherwise it's useless
apt-get -y --no-install-recommends install \
	libmariadb-dev-compat \
	libjpeg-dev \
	libjpeg-turbo8-dev \
	libjpeg8-dev \
	libavfilter-dev \
	libfuse-dev \
	mono-runtime \
	ocl-icd-opencl-dev

## Python installations
# pip3 install scikit-learn pandas pyyaml --break-system-packages || pip3 install scikit-learn pandas pyyaml
# Replacing old pip installation above with apt install for system-wide installations of packages given the
# new restrictions breaking system-wide pip install
apt-get -y --no-install-recommends install \
        python3-pandas \
	python3-yaml \
        python3-sklearn

## libgdal is needed for sf
apt-get install -y --no-install-recommends \
	libgdal-dev \
	default-libmysqlclient-dev \
	libmysqlclient-dev

## During the image build, use master.bioconductor.org rather than the
## CloudFront-cached bioconductor.org, which can lag behind for hours around
## releases. Scoped to this script; runtime defaults are unchanged.
## master.bioconductor.org is not behind a CDN and sometimes times out from
## CI runners; BiocManager then fails to load. Fall back to bioconductor.org
## when master does not respond.
BIOC_BUILD_HOST="https://master.bioconductor.org"
if ! curl -fsS -o /dev/null --connect-timeout 10 --max-time 30 \
    --retry 3 --retry-delay 5 --retry-all-errors \
    "${BIOC_BUILD_HOST}/config.yaml"; then
    echo "${BIOC_BUILD_HOST} is not responding; using https://bioconductor.org"
    BIOC_BUILD_HOST="https://bioconductor.org"
fi
export BIOCONDUCTOR_CONFIG_FILE="${BIOC_BUILD_HOST}/config.yaml"
BUILD_RPROFILE=$(mktemp --suffix=.Rprofile)
echo "options(BioC_mirror = \"${BIOC_BUILD_HOST}\")" > "$BUILD_RPROFILE"

## Posit Package Manager has no binaries for R-devel, so the devel images
## compile every CRAN package (and update) from source. R-universe builds
## CRAN binaries for R-devel on Ubuntu; prefer them during the build when
## available for this distro, architecture, and R version.
R_STATUS=$(Rscript -e 'cat(R.version$status)')
if [[ "$R_STATUS" == *"devel"* ]]; then
    R_MAJMIN=$(Rscript -e 'cat(R.version$major, sub("\\..*", "", R.version$minor), sep = ".")')
    . /etc/os-release
    RUNIVERSE_REPO="https://cran.r-universe.dev/bin/linux/${VERSION_CODENAME}-$(uname -m)/${R_MAJMIN}"
    # Check with R; curl is not available in all base images
    if Rscript -e "quit(status = tryCatch({ con <- url('${RUNIVERSE_REPO}/src/contrib/PACKAGES.gz', 'rb'); close(con); 0 }, error = function(e) 1))" 2>/dev/null; then
        echo "Using R-universe CRAN binaries: ${RUNIVERSE_REPO}"
        echo "options(repos = c(RUNIVERSE = \"${RUNIVERSE_REPO}\", getOption(\"repos\")))" >> "$BUILD_RPROFILE"
    else
        echo "No R-universe CRAN binaries at ${RUNIVERSE_REPO}; installing from source"
    fi
fi

export R_PROFILE_USER="$BUILD_RPROFILE"

Rscript -e 'install.packages("BiocManager", repos="https://cran.rstudio.com")'
Rscript -e "BiocManager::install(version='$BIOC_VERSION', update=TRUE, ask=FALSE)"
Rscript -e "BiocManager::install(c('devtools'))"

## Install preprocess core manually to disable threading https://github.com/Bioconductor/bioconductor_docker/issues/22
Rscript -e 'BiocManager::install("preprocessCore", configure.args = c(preprocessCore = "--disable-threading"), update=TRUE, force=TRUE, ask=FALSE, type="source")'

## clean up
rm -f "$BUILD_RPROFILE"
unset R_PROFILE_USER BIOCONDUCTOR_CONFIG_FILE
apt-get clean
apt-get autoremove -y
apt-get autoclean -y
rm -rf /var/lib/apt/lists/*
