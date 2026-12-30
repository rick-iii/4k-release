################################################################################
#
# fastfetch
#
################################################################################

FASTFETCH_VERSION = 2.68.1
FASTFETCH_SITE = $(call github,fastfetch-cli,fastfetch,$(FASTFETCH_VERSION))
FASTFETCH_LICENSE = MIT
FASTFETCH_LICENSE_FILES = LICENSE
FASTFETCH_INSTALL_STAGING = NO

# C-only, C23.  Disable every optional dependency so the build needs only
# the toolchain's libc: the Rick-III initramfs is deliberately minimal and
# fastfetch falls back to /proc-style detection when the optional backends
# are off.  (Threads stay on — fastfetch uses them internally.)
FASTFETCH_CONF_OPTS = \
	-DENABLE_CHAFA=OFF \
	-DENABLE_DBUS=OFF \
	-DENABLE_DCONF=OFF \
	-DENABLE_DDCUTIL=OFF \
	-DENABLE_DRM=OFF \
	-DENABLE_EET=OFF \
	-DENABLE_EGL=OFF \
	-DENABLE_ELF=OFF \
	-DENABLE_FREETYPE=OFF \
	-DENABLE_GIO=OFF \
	-DENABLE_GLX=OFF \
	-DENABLE_IMAGEMAGICK6=OFF \
	-DENABLE_IMAGEMAGICK7=OFF \
	-DENABLE_LIBZFS=OFF \
	-DENABLE_LTO=OFF \
	-DENABLE_LUA=OFF \
	-DENABLE_OPENCL=OFF \
	-DENABLE_PULSE=OFF \
	-DENABLE_QUICKJS=OFF \
	-DENABLE_RPM=OFF \
	-DENABLE_SQLITE3=OFF \
	-DENABLE_SYSTEM_YYJSON=OFF \
	-DENABLE_VADRM=OFF \
	-DENABLE_VAX11=OFF \
	-DENABLE_VDPAU=OFF \
	-DENABLE_VULKAN=OFF \
	-DENABLE_WAYLAND=OFF \
	-DENABLE_WCWIDTH=OFF \
	-DENABLE_XCB_RANDR=OFF \
	-DENABLE_XRANDR=OFF \
	-DENABLE_ZLIB=OFF

ifeq ($(BR2_PACKAGE_FASTFETCH),y)
define FASTFETCH_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/fastfetch $(TARGET_DIR)/usr/bin/fastfetch
endef
endif

$(eval $(cmake-package))
