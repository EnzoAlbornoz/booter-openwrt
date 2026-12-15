include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-booter
PKG_VERSION:=$(BOOTER_VERSION)
PKG_RELEASE:=$(BOOTER_REVISION)
PKG_LICENSE:=MPL-2.0

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-booter
  SECTION:=luci
  CATEGORY:=LuCI
  TITLE:=LuCI administration for Booter
  DEPENDS:=@(aarch64||x86_64) +luci-base +booter
endef

define Build/Compile
endef

define Package/luci-app-booter/install
	$(CP) ./root/* $(1)/
endef

$(eval $(call BuildPackage,luci-app-booter))
