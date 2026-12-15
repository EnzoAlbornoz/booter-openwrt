export const base = 'v0.4.1'

export def apk-version [tag: string] {
    if $tag !~ '^v[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta|rc)\.[0-9]+)?$' {
        error make {msg: $"Unsupported release tag: ($tag)"}
    }
    $tag | str substring 1.. | str replace -r '-(alpha|beta|rc)\.' '_$1'
}

export def validate-revision [revision: string] {
    if $revision !~ '^[1-9][0-9]*$' {
        error make {msg: 'Revision must be a positive integer'}
    }
}

export def with-temp [action: closure] {
    let tmp = (mktemp -d -p .work | path expand)
    try {
        do $action $tmp
    } catch {|err|
        rm -rf $tmp
        error make $err.raw
    }
    rm -rf $tmp
}
