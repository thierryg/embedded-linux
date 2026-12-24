################################################################################
#
# labd - a package built with a plain Makefile (generic-package)
#
################################################################################

LABD_VERSION = 1.0
LABD_SITE = $(BR2_EXTERNAL_EMBLAB_PATH)/package/labd/src
LABD_SITE_METHOD = local
LABD_LICENSE = MIT
LABD_LICENSE_FILES = LICENSE

define LABD_BUILD_CMDS
	$(MAKE) $(TARGET_CONFIGURE_OPTS) -C $(@D) all
endef

define LABD_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/labd $(TARGET_DIR)/usr/sbin/labd
	$(INSTALL) -D -m 0644 $(@D)/labd.conf $(TARGET_DIR)/etc/labd.conf
endef

define LABD_INSTALL_INIT_SYSV
	$(INSTALL) -D -m 0755 $(LABD_PKGDIR)/S80labd $(TARGET_DIR)/etc/init.d/S80labd
endef

define LABD_INSTALL_INIT_SYSTEMD
	$(INSTALL) -D -m 0644 $(LABD_PKGDIR)/labd.service \
		$(TARGET_DIR)/usr/lib/systemd/system/labd.service
endef

# name  uid gid  password  home  shell  groups  comment
define LABD_USERS
	labd -1 labd -1 * - - - Status daemon
endef

$(eval $(generic-package))
