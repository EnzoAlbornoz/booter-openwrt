#!/usr/bin/env -S unshare -Urnpf --kill-child nu --no-config-file
#MISE description="Serve iPXE on isolated loopback after an amd64 build"

use ../lib/common.nu *
use std/assert

def main [apk?: path] {
    let version = $"(apk-version $base)-r1"
    let package = ($apk | default $"dist/($version)/booter-($version)-x86_64.apk")
    let tool = (glob '.work/openwrt-sdk-*-x86-64_*/staging_dir/host/bin/apk' | first)
    ^ip link set lo up
    with-temp {|tmp|
        ^$tool extract --allow-untrusted --no-chown --destination $tmp $package
        let log = $"($tmp)/server.log"
        let server = (job spawn --auto-kill {
            ^$"($tmp)/usr/sbin/booter" --api-listen-address=127.0.0.1 --api-advertise-address=127.0.0.1 --disable-dhcp-proxy --talos-version=v1.12.0 out+err> $log
        })
        try {
            let script = (^curl -fs --retry 4 --retry-connrefused http://127.0.0.1:50084/ipxe/init.ipxe)
            assert ($script | str starts-with '#!ipxe')
            print 'iPXE init script OK'
            for item in [
                [url arch];
                ['http://127.0.0.1:50084/tftp/arm64/snp.efi' ARM64]
                ['tftp://127.0.0.1/snp.efi' x86-64]
            ] {
                let description = (^curl -fsS --max-time 5 $item.url | ^file -)
                print $description
                assert ($description | str contains $item.arch)
            }
        } catch {|err|
            print -e (open -r $log)
            error make $err.raw
        }
        job kill $server
    }
}
