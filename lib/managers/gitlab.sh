# shellcheck shell=bash disable=SC2154,SC2034
# gitlab.sh: the gitlab manager (gitlab.com releases) and its requests. Loaded
# by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: the results (latest_tag, asset_url …) are read outside it.

# Sets release_json for GitLab project path $1. Returns 1 to skip this item. A
# 429 skips GitLab items only, unlike GitHub's stop: other managers still work.
GITLAB_RATE_LIMITED=0
gitlab_releases() {
    local project="$1" code
    if (( GITLAB_RATE_LIMITED )); then
        say "⚠ ${PROGRESS_LABEL:-}: GitLab rate limit reached earlier this run, skipping"
        return 1
    fi

    http_get "https://gitlab.com/api/v4/projects/$(urlencode "$project")/releases"
    code="$HTTP_CODE" release_json="$HTTP_BODY"
    debug "GitLab $project → HTTP $code"

    case "$code" in
        200) return 0 ;;
        429)
            GITLAB_RATE_LIMITED=1
            say "✗ ${PROGRESS_LABEL:-}: GitLab rate limit reached, skipping"
            ;;
        404) say "⚠ ${PROGRESS_LABEL:-}: GitLab project $project not found (HTTP 404), skipping" ;;
        000) say "⚠ ${PROGRESS_LABEL:-}: no response from GitLab, skipping" ;;
        *)   say "⚠ ${PROGRESS_LABEL:-}: GitLab request failed (HTTP $code), skipping" ;;
    esac
    return 1
}

urlencode() {
    printf '%s' "$1" | sed \
        -e 's|/|%2F|g' \
        -e 's| |%20|g' \
        -e 's|\[|%5B|g' \
        -e 's|\]|%5D|g' \
        -e 's|@|%40|g' \
        -e 's|:|%3A|g'
}

pick_gitlab_asset() {
    local json="$1" regex="$2"
    jq -r --arg pat "$regex" '
        if type != "array" then empty else
            [ .[]
              | . as $r
              | ([ ($r.assets.links // [])[] | select(.name | test($pat)) ][0]) as $a
              | select($a != null)
              | [$r.tag_name, ($a.direct_asset_url // $a.url), $a.name] ]
            | (.[0] // empty) | @tsv
        end' <<<"$json" 2>/dev/null
}

# Sets the resolve_latest_asset results from the newest release with a
# matching link.
gitlab_resolve() {
    require_keys "gitlab manager" repo_url || return 1
    local asset_pat
    asset_regex gitlab || return 1
    # accept the project's web address however it was copied
    local release_json project="${repo_url#*://gitlab.com/}"
    project="${project%/}"; project="${project%.git}"
    gitlab_releases "$project" || return
    local result
    result=$(pick_gitlab_asset "$release_json" "$asset_pat")
    # the link's own name: URLs often end in /download or carry ?job=…
    IFS=$'\t' read -r latest_tag asset_url asset_name <<<"$result"
    asset_name="${asset_name//\//_}"
}

# make's link reader (update-tools make): the release, its asset and the pattern for it.
gitlab_from_link() {
    local project="${link#*gitlab.com/}"
    project="${project%%/-/*}"; project="${project%/}"; project="${project%.git}"
    PROGRESS_LABEL="$project"
    gitlab_releases "$project" || exit 1
    # an asset's link ends in /download, so find its name in the list
    wanted=$(jq -r --arg u "$link" '[.[].assets.links[]? | select(.url == $u or .direct_asset_url == $u) | .name][0] // empty' <<<"$release_json" 2>/dev/null)
    choose_asset "$release_json" '(.assets.links // [])[].name'
    manager=gitlab repo_url="https://gitlab.com/$project"
    asset_pattern '(.assets.links // [])[].name'
    default_name=$(clean_name "${project##*/}")
}
