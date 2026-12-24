################################################################################
#
# labinfo - a package built with the autotools (autotools-package)
#
################################################################################

LABINFO_VERSION = 1.0
LABINFO_SITE = $(BR2_EXTERNAL_EMBLAB_PATH)/package/labinfo/src
LABINFO_SITE_METHOD = local
LABINFO_LICENSE = MIT
LABINFO_LICENSE_FILES = LICENSE
# The sources contain configure.ac and Makefile.am only: generate the rest.
LABINFO_AUTORECONF = YES

$(eval $(autotools-package))
