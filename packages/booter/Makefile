include $(TOPDIR)/rules.mk

PKG_NAME:=booter
PKG_VERSION:=$(BOOTER_VERSION)
PKG_RELEASE:=$(BOOTER_REVISION)
PKG_LICENSE:=MPL-2.0
PKG_LICENSE_FILES:=LICENSE

include $(INCLUDE_DIR)/package.mk

define Package/booter
  SECTION:=net
  CATEGORY:=Network
  TITLE:=Talos PXE boot server
  URL:=https://github.com/siderolabs/booter
  DEPENDS:=@(aarch64||x86_64) +ca-bundle
endef

define Package/booter/conffiles
/etc/config/booter
endef

define Build/Prepare
	$(CP) $(BOOTER_SOURCE)/. $(PKG_BUILD_DIR)/
endef

define Build/Compile
	cd $(PKG_BUILD_DIR) && CGO_ENABLED=0 GOOS=linux GOARCH=$(if $(CONFIG_aarch64),arm64,amd64) \
		$(BOOTER_GO) build -mod=readonly -trimpath -buildvcs=false -ldflags="-s -w" -o booter ./cmd/booter
endef

define Package/booter/install
	$(INSTALL_DIR) $(1)/usr/sbin $(1)/etc/config $(1)/etc/init.d
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/booter $(1)/usr/sbin/
	$(INSTALL_BIN) ./files/booter.init $(1)/etc/init.d/booter
	$(INSTALL_CONF) ./files/booter.config $(1)/etc/config/booter
	$(INSTALL_DIR) $(1)/usr/share/licenses/booter
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/LICENSE $(1)/usr/share/licenses/booter/LICENSE
endef

$(eval $(call BuildPackage,booter))
