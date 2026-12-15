#!/usr/bin/env -S nu --no-config-file
#MISE description="Publish APKs and checksums to GitHub Releases"

use std/assert

def main [] {
    let files = (glob 'dist/*.apk' | sort | each {|p| $p | path basename })
    assert equal ($files | length) 4
    cd dist
    ^sha256sum ...$files | save -f SHA256SUMS
    let notes = $"Source: https://github.com/siderolabs/booter/releases/tag/($env.UPSTREAM) — download both APKs for your architecture. See README for installation."
    ^gh release create $env.NAME ...$files SHA256SUMS --repo $env.GITHUB_REPOSITORY --target $env.GITHUB_SHA --title $"Booter ($env.NAME) for OpenWrt" $"--prerelease=($env.PRE)" --notes $notes
}
