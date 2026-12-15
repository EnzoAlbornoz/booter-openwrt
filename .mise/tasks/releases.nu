#!/usr/bin/env -S nu --no-config-file
#MISE description="Plan missing GitHub releases"

use ../lib/common.nu *

def releases [repo: string] {
    let headers = if ($env.GH_TOKEN? | is-empty) { [] } else {
        ['-H' $"Authorization: Bearer ($env.GH_TOKEN)"]
    }
    mut results = []
    mut page = 1
    loop {
        let url = $"https://api.github.com/repos/($repo)/releases?per_page=100&page=($page)"
        let batch = (^curl --retry 4 -fsSL ...$headers $url | from json)
        $results = ($results | append ($batch | where draft == false))
        if ($batch | length) < 100 { break }
        $page += 1
    }
    $results
}

export def plan [upstream: list, published: list, requested: string = '', revision: string = '1'] {
    validate-revision $revision
    if $requested != '' and $requested not-in $upstream.tag_name {
        error make {msg: 'Select a published upstream tag'}
    }
    let baseline = ($upstream | where tag_name == $base | first | get published_at)
    let jobs = ($upstream | sort-by published_at | each {|release|
        let tag = $release.tag_name
        let name = $"($tag)-r($revision)"
        if $name in $published { return null }
        if $requested != '' {
            if $tag != $requested { return null }
        } else if $release.published_at < $baseline {
            return null
        }
        {
            tag: $tag
            revision: $revision
            name: $name
            apk: $"(apk-version $tag)-r($revision)"
            prerelease: $release.prerelease
        }
    })
    # A backfill or prerelease must not replace a newer stable feed.
    let stable = ($upstream | where prerelease == false | each {|r| $r.tag_name })
    let latest = ($published | append ($jobs | each {|j| $j.name })
        | where {|name| ($name | str replace -r '-r[0-9]+$' '') in $stable }
        | sort --natural | last 1)
    $jobs | each {|job| $job | insert feed ($job.name in $latest) }
}

export def main [] {
    let upstream = (releases 'siderolabs/booter')
    let published = (releases $env.GITHUB_REPOSITORY | each {|r| $r.tag_name })
    let requested = ($env.REQUESTED_TAG? | default '')
    let revision = ($env.REVISION_NUMBER? | default --empty '1')
    let matrix = (plan $upstream $published $requested $revision | to json --raw)
    if $env.GITHUB_OUTPUT? != null {
        $"releases=($matrix)\n" | save --append $env.GITHUB_OUTPUT
    }
    print $matrix
}
