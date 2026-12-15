#!/usr/bin/env -S nu --no-config-file
#MISE description="Build both APKs (optional argument: amd64 or arm64)"

use ../lib/common.nu *
use std/assert

const openwrt = '25.12.6'
const targets = {
    amd64: {
        target: 'x86/64'
        arch: 'x86_64'
        machine: 0x[3e 00]
        sha: '1864152619092e781fa36a401960c8e9ae42d6a364c44ee5f0b197ca5f3c0fcc'
    }
    arm64: {
        target: 'armsr/armv8'
        arch: 'aarch64_generic'
        machine: 0x[b7 00]
        sha: 'cbf3343bc3d6dc6180fc84077b966c13596a79904adaadbfe68409d563b0b596'
    }
}
const packages = [booter luci-app-booter]

def download [url: string, dest: path, digest?: string, --auth: string] {
    if not ($dest | path exists) {
        let tmp = $"($dest).part"
        let headers = if $auth == null { [] } else { ['-H' $auth] }
        ^curl -fsSL --retry 4 ...$headers -o $tmp $url
        mv -f $tmp $dest
    }
    let actual = (open --raw $dest | hash sha256)
    if $digest != null and $actual != $digest {
        rm $dest
        error make {msg: $"SHA256 mismatch: ($url)"}
    }
    print $"($dest) ($actual)"
}

def manifest [ref: string, auth: string] {
    let accept = 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.oci.image.manifest.v1+json'
    ^curl -fsSL --retry 4 -H $auth -H $accept $"https://ghcr.io/v2/siderolabs/ipxe/manifests/($ref)" | from json
}

def fetch-assets [src: path] {
    let image = (open -r $"($src)/Dockerfile" | parse -r 'ghcr.io/siderolabs/ipxe:(?<tag>[\w.-]+)' | first | get tag)
    let token = (^curl -fsSL --retry 4 'https://ghcr.io/token?service=ghcr.io&scope=repository:siderolabs/ipxe:pull' | from json | get token)
    let auth = $"Authorization: Bearer ($token)"
    let index = (manifest $image $auth).manifests
    # Both client architectures are embedded even in a single-target build.
    for arch in ($targets | columns) {
        let entry = ($index | where platform.os == linux and platform.architecture == $arch | first)
        let layers = (manifest $entry.digest $auth).layers
        assert equal ($layers | length) 1
        let digest = ($layers.0.digest | str replace 'sha256:' '')
        assert ($digest =~ '^[a-f0-9]{64}$')
        let blob = $".work/($digest)"
        download $"https://ghcr.io/v2/siderolabs/ipxe/blobs/sha256:($digest)" $blob $digest --auth $auth
        let files = if $arch == 'amd64' {
            [ipxe.efi snp.efi kpxe/undionly.kpxe.bin kpxe/undionly.kpxe.zinfo]
        } else { [ipxe.efi snp.efi] }
        let dest = $"($src)/internal/server/ipxe/data/($arch)"
        mkdir $dest
        ^tar -xzf $blob -C $dest --strip-components=2 ...($files | each {|f| $"usr/libexec/($f)" })
    }
}

def prepare [tag: string, src: path] {
    let archive = $".work/($tag).tar.gz"
    let url = $"https://codeload.github.com/siderolabs/booter/tar.gz/refs/tags/($tag)"
    if $tag == $base {
        download $url $archive '6be40d0b79b2b2214386f7d11e62e1de58ac87a2f4344a264a7a7b94fa8a2228'
    } else {
        download $url $archive
    }
    ^tar -xzf $archive -C .work
    fetch-assets $src
    $tag | save -f $"($src)/internal/version/data/tag"
}

def verify [sdk: path, apk: path, arch: string, tag: string] {
    let tool = $"($sdk)/staging_dir/host/bin/apk"
    ^$tool verify --allow-untrusted -v $apk
    with-temp {|tmp|
        ^$tool extract --allow-untrusted --no-chown --destination $tmp $apk
        if ($apk | path basename | str starts-with 'luci-') {
            assert ($"($tmp)/www/luci-static/resources/view/booter.js" | path exists)
        } else {
            let binary = $"($tmp)/usr/sbin/booter"
            let header = (^head -c 20 $binary | into binary)
            assert equal ($header | bytes at 0..<6) 0x[7f454c460201]
            assert equal ($header | bytes at 18..<20) ($targets | get $arch | get machine)
            if $arch == 'amd64' {
                let output = (^$binary --version | str trim)
                print $output
                assert ($tag in ($output | split row ' '))
            }
        }
    }
}

export def get-sdk [arch: string] {
    let target = ($targets | get $arch)
    let name = $"openwrt-sdk-($openwrt)-($target.target | str replace '/' '-')_gcc-14.3.0_musl.Linux-x86_64"
    let sdk = $".work/($name)"
    if not ($sdk | path exists) {
        let archive = $".work/($arch).tar.zst"
        download $"https://downloads.openwrt.org/releases/($openwrt)/targets/($target.target)/($name).tar.zst" $archive $target.sha
        ^tar -xf $archive -C .work
    }
    $sdk | path expand
}

def build [arch: string, tag: string] {
    let target = ($targets | get $arch)
    let sdk = (get-sdk $arch)
    for pkg in $packages {
        let dest = $"($sdk)/package/($pkg)"
        rm -rf $dest
        cp -r $"packages/($pkg)" $dest
    }
    cp -f .mise/sdk.config $"($sdk)/.config"
    for goal in [defconfig package/booter/clean package/luci-app-booter/clean package/booter/compile package/luci-app-booter/compile] {
        ^make -C $sdk -s $goal V=s
    }
    let version = $"($env.BOOTER_VERSION)-r($env.BOOTER_REVISION)"
    mkdir $"dist/($version)"
    for pkg in $packages {
        let apk = $"($sdk)/bin/packages/($target.arch)/base/($pkg)-($version).apk"
        verify $sdk $apk $arch $tag
        let dest = $"dist/($version)/($pkg)-($version)-($target.arch).apk"
        cp -f $apk $dest
        print $dest
    }
}

def main [arch?: string, --tag: string, --revision: string] {
    let release = ($tag | default $env.BOOTER_TAG? | default $base)
    $env.BOOTER_REVISION = ($revision | default $env.REVISION_NUMBER? | default '1')
    validate-revision $env.BOOTER_REVISION
    $env.BOOTER_VERSION = (apk-version $release)
    let arches = ($targets | columns)
    assert ($arch == null or $arch in $arches) 'Expected amd64 or arm64'
    $env.BOOTER_GO = (which go | first | get path)
    mkdir .work
    $env.BOOTER_SOURCE = ($".work/booter-($release | str substring 1..)" | path expand)
    prepare $release $env.BOOTER_SOURCE
    for target in (if $arch == null { $arches } else { [$arch] }) {
        build $target $release
    }
}
