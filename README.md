# Booter for OpenWrt

Two APKs for OpenWrt **25.12** (built with the 25.12.6 SDK):

* `packages/booter` builds [Sidero Labs Booter](https://github.com/siderolabs/booter)
  from source and runs it under procd with `/etc/config/booter`.
* `packages/luci-app-booter` adds **Services → Booter** with status, network
  and Talos image settings. It is optional for command-line installations.

## Install

On the router, run `apk --print-arch` and `df -h /overlay /tmp`. Choose
`x86_64` (amd64) or `aarch64_generic` (arm64). Match the **APK architecture**,
not just `uname -m`; other ARM package targets are not built. Allow at least
80 MiB of free installed space plus room for dependencies, and about 23 MiB
for downloads. Use an OpenWrt installation with LuCI for the web interface.

From **Releases** in this repository download `SHA256SUMS` and both APKs
ending in your architecture. Copy them into a new directory on the router
and run there as root:

```sh
arch=$(apk --print-arch)
grep -- "-${arch}.apk$" SHA256SUMS > selected.sums
sha256sum -c selected.sums && apk update &&
  apk add --allow-untrusted ./booter-*-"$arch".apk ./luci-app-booter-*-"$arch".apk
/etc/init.d/booter enable
/etc/init.d/rpcd restart
```

These are standalone APKs, not signed by OpenWrt. Only use `--allow-untrusted`
for packages from a release you trust. For CLI only, download just Booter,
check its checksum and omit the LuCI APK and rpcd restart. Upgrade with the same
procedure from a fresh directory. Log back in to LuCI after restarting rpcd.

## Configure PXE

Booter starts **disabled**. In **Services → Booter**, set the advertised
address to the router's LAN IP, select the LAN device, enable Booter and
**Save & Apply**. Equivalent CLI example (adjust the IP and device):

```sh
uci set booter.main.api_advertise_address='192.168.1.1'
uci set booter.main.api_listen_address='192.168.1.1'
uci set booter.main.dhcp_proxy_iface_or_ip='br-lan'
uci set booter.main.enabled='1'
uci commit booter
/etc/init.d/booter restart
/etc/init.d/booter status
logread -e booter
```

Keep clients on the boot LAN. Booter serves TFTP on UDP 69, HTTP on TCP
50084 by default, and proxy DHCP on UDP 4011. Allow these on the boot LAN
and avoid running a second TFTP server on the same address. Booter needs
DNS and HTTPS access to the Talos Image Factory.

* **dnsmasq on this router:** keep `disable_dhcp_proxy_broadcast=1` to
  leave UDP 67 to dnsmasq. Configure DHCP to provide PXE boot information.
  For example, on a dedicated x86-64 UEFI LAN, add this section to
  `/etc/config/dhcp` and restart dnsmasq (use your own LAN address):

  ```uci
  config boot 'talos'
          option filename 'snp.efi'
          option servername 'booter'
          option serveraddress '192.168.1.1'
  ```

  Use `snp-arm64.efi` for ARM64 UEFI or `undionly.kpxe` for legacy BIOS.
  For mixed clients select filenames by DHCP option 93 on your DHCP server.
* **DHCP on another host:** if UDP 67 is free locally, uncheck **Disable DHCP
  broadcasts** for Booter to answer PXE discovery alongside the address server.

UCI keys follow `booter --help` with hyphens replaced by underscores. Use
`list extensions 'siderolabs/qemu-guest-agent'` for each extension and
`option extra_kernel_args 'arg1=value arg2=value'` for kernel arguments.
Upstream logs these arguments. A `schematic_id` replaces both settings;
do not combine them. Leave `talos_version` blank for latest stable.
To stop persistently, set `booter.main.enabled=0`, commit and restart.

## Build and test

Use an x86-64 Linux host, a checkout path without spaces, and [mise](https://mise.jdx.dev/).
Install OpenWrt SDK prerequisites (on Ubuntu: `build-essential gawk rsync wget
zstd libncurses-dev curl git file unzip perl python3`), then as a regular user:

```sh
mise trust
mise install
mise run check
mise run build                   # both architectures
mise run build arm64             # or amd64
mise run smoke                   # default amd64 APK, isolated loopback
BOOTER_TAG=v0.4.1 REVISION_NUMBER=2 mise run build
```

Mise discovers executable Nushell tasks in `.mise/tasks/`. Run `mise tasks`
to list them. The build task uses `.mise/sdk.config` for both targets.
It downloads the tagged source, extracts both sets of embedded
iPXE files from the OCI image named in the upstream Dockerfile, and stages
both package directories in each SDK. It checks SDK and layer SHA256s, runs
Go with CGO disabled, verifies and extracts the APKs, checks ELF architecture
and runs the amd64 version command. SDK warnings about absent feed definitions
are expected: `ca-bundle` and `luci-base` are resolved on the router.
Output is `dist/<version>-r<revision>/`; `.work/` is disposable.
The optional smoke test needs unprivileged user/network namespaces, `ip`,
`file`, and curl with TFTP. Pass an alternate amd64 APK path as its argument.

## Publish

Push the repository to GitHub with `master` as the default branch, Actions
enabled and permission for the publish job to write repository contents.
No personal token is needed.

**OpenWrt packages** checks upstream once a day at **00:17 UTC**. It builds
only missing releases from `v0.4.1` onward and retries failures on the next
scan. If everything is current, the build and publish jobs are skipped.
Pushes do not trigger releases. Pull requests run checks only.

To check immediately, go to **Actions → OpenWrt packages → Run workflow**,
select `master`, leave the upstream tag blank and click **Run workflow**.
You can also run `gh workflow run release.yml --ref master`.
Preview the release matrix with `GITHUB_REPOSITORY=owner/repo mise run releases`.

For a packaging change, use the same form, enter the original upstream tag
and increment the revision. The revision is ignored without a tag. Example:
`v0.4.1` + revision `2` produces GitHub release `v0.4.1-r2` and APK version
`0.4.1-r2`; the binary still reports `v0.4.1`. New upstream tags start at
`r1`. Standard `-alpha.N`, `-beta.N` and `-rc.N` prereleases map to APK
`_alphaN`, `_betaN` and `_rcN`. Published revisions are skipped.

## License

The OpenWrt packaging, LuCI application and build tools are licensed under
the [Mozilla Public License 2.0](LICENSE), matching
[Sidero Labs Booter](https://github.com/siderolabs/booter/blob/main/LICENSE).
The `booter` APK installs the license at `/usr/share/licenses/booter/LICENSE`.
Third-party components, including the embedded iPXE binaries, retain their
respective licenses.
