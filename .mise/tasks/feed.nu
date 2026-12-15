#!/usr/bin/env -S nu --no-config-file
#MISE description="Sign release APKs and create an OpenWrt APK v3 feed"

use std/assert
use ../lib/common.nu [with-temp]
use build.nu [get-sdk]

def main [version: string] {
    assert ($version =~ '^[0-9]+\.[0-9]+\.[0-9]+(_(alpha|beta|rc)[0-9]+)?-r[1-9][0-9]*$')
    let signing_key = $env.APK_SIGNING_KEY
    hide-env APK_SIGNING_KEY
    mkdir .work
    let apk = $"(get-sdk amd64)/staging_dir/host/bin/apk"
    let feed = ('dist/feed' | path expand)
    rm -rf $feed
    mkdir $feed
    cp booter.pem $feed
    with-temp {|tmp|
        let key = $"($tmp)/signing.pem"
        $"($signing_key | str trim)\n" | save $key
        assert equal (^openssl pkey -in $key -pubout | str trim) (open -r booter.pem | str trim)
        for arch in [x86_64 aarch64_generic] {
            let dir = $"($feed)/($arch)"
            mkdir $dir
            for pkg in [booter luci-app-booter] {
                let file = $"dist/($pkg)-($version)-($arch).apk"
                ^$apk adbsign --allow-untrusted --sign-key $key $file
                ^$apk verify --keys-dir $feed -v $file
                cp $file $"($dir)/($pkg)-($version).apk"
            }
            let index = $"($dir)/Packages.adb"
            ^$apk mkndx --keys-dir $feed --sign-key $key -o $index ...(glob $"($dir)/*.apk")
            ^$apk verify --keys-dir $feed -v $index
        }
    }
}
