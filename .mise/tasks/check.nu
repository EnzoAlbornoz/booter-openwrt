#!/usr/bin/env -S nu --no-config-file
#MISE description="Check workflows, release planning, procd and LuCI"

use std/assert
use ../lib/common.nu [base apk-version]
use releases.nu [plan]

def check-releases [] {
    let upstream = [
        [tag_name published_at prerelease];
        ['v0.4.0' '2026-10-01' false]
        [$base '2026-10-29' false]
        ['v0.5.0-rc.1' '2026-11-10' true]
        ['v0.5.0' '2026-11-12' false]
    ]
    let published = [$"($base)-r1"]
    let jobs = (plan $upstream $published)
    assert equal $jobs.apk ['0.5.0_rc1-r1' '0.5.0-r1']
    assert $jobs.0.prerelease
    assert equal $jobs.feed [false true]
    let all = ($upstream | each {|r| $"($r.tag_name)-r1" })
    assert equal (plan $upstream $all | to json --raw) '[]'
    let rebuild = (plan $upstream $published $base '2' | first)
    assert equal $rebuild.apk $"(apk-version $base)-r2"
    assert equal $rebuild.tag $base
    assert $rebuild.feed
    assert not (plan $upstream ['v0.5.0-r1'] $base '2' | first | get feed)
    assert error { plan $upstream $published $base '0' }
    assert error { apk-version 'v0.4.1/../../master' }
    print 'Release selection, deduplication and version validation OK'
}

# Run the actual rc.common shell functions with mocked UCI and procd helpers.
def service-command [enabled: string] {
    ^bash tests/procd.bash $enabled | lines
}

def check-service [] {
    assert equal (service-command '0') []
    assert equal (service-command '1') [
        '/usr/sbin/booter' '--api-port=50085' '--extra-kernel-args=a=1 b=$(echo unsafe) *'
        '--extensions=one' '--extensions=two' '--disable-dhcp-proxy-broadcast'
    ]
    print 'Disabled service and procd argument handling OK'
}

def check-luci [] {
    let root = 'packages/luci-app-booter/root'
    let page = (open $"($root)/usr/share/luci/menu.d/luci-app-booter.json" | get 'admin/services/booter')
    let role = (open $"($root)/usr/share/rpcd/acl.d/luci-app-booter.json" | get $page.depends.acl.0)
    assert equal $role.write.uci [booter]
    ^node --check $"($root)/www/luci-static/resources/view/($page.action.path).js"
    print 'LuCI menu, ACL and view syntax OK'
}

^actionlint .github/workflows/*.yml
check-releases
check-service
check-luci
