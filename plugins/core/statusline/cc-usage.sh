#!/bin/bash
# statusline-version: 3
# 5-hour or weekly usage segment for the ccstatusline custom-command widget
# (preserveColors:true). $1 selects which window:
#   d -> "5H: <5h>%  / <time to 5h reset>"
#   w -> "W: <7day>% / <time to weekly reset>"
# Fetches api.anthropic.com/api/oauth/usage (the same endpoint Claude Code uses)
# with the OAuth token from the macOS Keychain or .credentials.json in the
# Claude configuration directory,
# caches it 30 min, and refreshes in a detached background job so the render
# never blocks. A lock keeps the two calls (d and w) from fetching twice.
# Countdowns are recomputed every render from the cached reset timestamps, so
# they stay accurate while the cached percentages are stale.
# CC_USAGE_FEED names an optional file with the same response that another local
# job keeps fresh. While that file is ours and younger than
# CC_USAGE_FEED_MAX_AGE seconds (default 720), the segment reads it and does not
# call the API; when it is missing or old, the script fetches as above.
# One host can run sessions as several users. A
# fixed /tmp path meant whoever wrote first owned the file and the other read a
# stranger's quota with no sign it was wrong. The cache, the lock AND the
# snapshot move together: making only one of them private would attach a
# confident identity to another user's numbers.
cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
state="/tmp/claude-usage-$(id -u)"
# A custom configuration directory can sign in to another account: give it its
# own cache, lock and snapshot. The default path stays the same for readers of
# the snapshot.
if [ -n "$CLAUDE_CONFIG_DIR" ]; then
    # Hash the resolved path: a relative value or a trailing slash must not
    # merge or split the caches of different directories.
    d=$(cd "$CLAUDE_CONFIG_DIR" 2>/dev/null && pwd -P) || d=$CLAUDE_CONFIG_DIR
    state="$state-$(printf '%s' "$d" | cksum | cut -d' ' -f1)"
fi
mkdir -p "$state" 2>/dev/null
# /tmp is shared: another user can create this path first. Use the directory
# only if it is ours and not a symlink.
if [ -L "$state" ] || [ ! -d "$state" ] || [ ! -O "$state" ]; then
    printf '…'
    exit 0
fi
chmod 700 "$state" 2>/dev/null    # mkdir alone is subject to umask
cache="$state/cache.json"
lock="$state/lock"
snapshot="$state/snapshot.json"
ttl=${CC_USAGE_TTL:-1800}   # 30 min — usage moves slowly, don't hammer the API

# One-time migration: adopt the old shared cache only if it is ours. Another
# user's file is ignored, never read.
legacy=/tmp/claude-usage.json
if [ -z "$CLAUDE_CONFIG_DIR" ] && [ ! -f "$cache" ] && [ -f "$legacy" ] && [ -O "$legacy" ]; then
    mv -f "$legacy" "$cache" 2>/dev/null
fi
GRAY=$'\033[38;2;142;142;142m'
R=$'\033[0m'

# Portable epoch mtime. GNU/Linux stat wants `-c %Y`; BSD/macOS wants `-f %m`.
# Don't chain them with `||`: GNU `stat -f %m` on an existing file means
# --file-system, half-succeeds, and pollutes stdout with a filesystem block
# instead of failing over. Probe the dialect once against /dev/null (present on
# both) and bind mtime() to the form that actually works.
if stat -c %Y /dev/null >/dev/null 2>&1; then
    mtime() { stat -c %Y "$1" 2>/dev/null || echo 0; }
else
    mtime() { stat -f %m "$1" 2>/dev/null || echo 0; }
fi

fill() {  # green(low) -> red(high) ramp for a 0-100 percent
    local p=${1%.*}
    if   [ "$p" -ge 90 ]; then printf '\033[38;5;196m'
    elif [ "$p" -ge 80 ]; then printf '\033[38;5;208m'
    elif [ "$p" -ge 70 ]; then printf '\033[38;5;214m'
    elif [ "$p" -ge 60 ]; then printf '\033[38;5;226m'
    elif [ "$p" -ge 50 ]; then printf '\033[38;5;190m'
    elif [ "$p" -ge 40 ]; then printf '\033[38;5;154m'
    elif [ "$p" -ge 30 ]; then printf '\033[38;5;118m'
    else                       printf '\033[38;5;46m'
    fi
}

countdown() {  # seconds remaining -> D.HHd / H.MMh / M.SSm / Ss (sub-unit, 2 digits).
    local t=$1                     # "…" if the reset already passed: cache is stale
    [ "$t" -le 0 ] && { printf '…'; return; }   # (data mid-refresh), not truly 0.
    if   [ "$t" -ge 86400 ]; then printf '%d.%02dd' "$(( t / 86400 ))" "$(( t % 86400 / 3600 ))"
    elif [ "$t" -ge 3600 ];  then printf '%d.%02dh' "$(( t / 3600 ))"  "$(( t % 3600 / 60 ))"
    elif [ "$t" -ge 60 ];    then printf '%d.%02dm' "$(( t / 60 ))"    "$(( t % 60 ))"
    else                          printf '%ds' "$t"
    fi
}

now=$(date +%s)
age=99999
[ -f "$cache" ] && age=$(( now - $(mtime "$cache") ))

# The feed replaces the cache while it is fresh. The lock then keeps the refresh
# cadence for the Codex snapshot, because the cache file no longer ages.
src=$cache
feed=${CC_USAGE_FEED:-}
if [ -n "$feed" ] && [ -f "$feed" ] && [ ! -L "$feed" ] && [ -O "$feed" ] \
   && [ "$(( now - $(mtime "$feed") ))" -le "${CC_USAGE_FEED_MAX_AGE:-720}" ]; then
    src=$feed
fi

case "$1" in
    w) label=W;  key=seven_day ;;
    *) label=5H; key=five_hour ;;
esac

data=
if [ -f "$src" ]; then
    data=$(jq -r --arg key "$key" '
        def reset_epoch:
            try (.resets_at // "" | sub("\\.[0-9]+"; "") |
                 sub("\\+00:00$"; "Z") | fromdateiso8601) catch "";
        .[$key] as $window |
        [(.five_hour | reset_epoch),
         ($window | if . == null or . == false then "" else .utilization // 0 end),
         ($window | reset_epoch)] | join("|")
    ' "$src" 2>/dev/null)
fi
IFS='|' read -r fr pct epoch <<< "$data"

# Refetch when the cache is older than the TTL, or when the cached 5-hour reset
# has already passed (the window rolled over) — a definitive staleness signal
# that should not wait out the full TTL.
stale=0
if [ "$src" = "$feed" ]; then
    [ -f "$lock" ] && [ "$(( now - $(mtime "$lock") ))" -le "$ttl" ] || stale=1
else
    [ "$age" -gt "$ttl" ] && stale=1
    [ -n "$fr" ] && [ "$fr" -le "$now" ] && stale=1
fi

if [ "$stale" = 1 ]; then
    lockage=99999
    [ -f "$lock" ] && lockage=$(( now - $(mtime "$lock") ))
    if [ "$lockage" -gt 15 ]; then   # only one of the d/w calls actually fetches
        : > "$lock"
        [ "$src" = "$feed" ] || (
            token="$CLAUDE_CODE_OAUTH_TOKEN"
            # The default Keychain entry belongs to the default configuration
            # directory. A custom one uses only its own .credentials.json: no
            # numbers are better than the numbers of another account.
            if [ -z "$token" ] && [ -z "$CLAUDE_CONFIG_DIR" ] && command -v security >/dev/null 2>&1; then
                token=$(security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null \
                            | jq -r '.claudeAiOauth.accessToken // empty')
            fi
            if [ -z "$token" ] && [ -f "$cfg/.credentials.json" ]; then
                token=$(jq -r '.claudeAiOauth.accessToken // empty' "$cfg/.credentials.json" 2>/dev/null)
            fi
            if [ -n "$token" ]; then
                # Identity is bound to the FETCH, not to the file: read the
                # account before and after the request and discard the response
                # if it changed. An account switch mid-window is exactly how a
                # snapshot acquires a confident wrong name.
                scope_of() {
                    jq -c '.oauthAccount | if . == null then null else {
                        account_uuid: .accountUuid,
                        organization_uuid: (.organizationUuid // ""),
                        rate_limit_tier: (.organizationRateLimitTier // .userRateLimitTier // ""),
                        email: (.emailAddress // "")
                    } end' "${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json" 2>/dev/null || echo null
                }
                before=$(scope_of)
                # The header goes through stdin: in the arguments, other users
                # of the host can read the token in the process list.
                resp=$(printf 'Authorization: Bearer %s\n' "$token" | curl -s --max-time 5 \
                           -H @- \
                           -H "anthropic-beta: oauth-2025-04-20" \
                           -H "User-Agent: claude-code/2.1.34" \
                           "https://api.anthropic.com/api/oauth/usage")
                after=$(scope_of)
                if echo "$resp" | jq -e '.five_hour' >/dev/null 2>&1; then
                    printf '%s' "$resp" > "$cache.tmp" && mv "$cache.tmp" "$cache"
                    # The snapshot is a metrics document that leaves this machine:
                    # it carries the quota scope and the two windows, never the
                    # token. fetched_at is the response time, so forwarding it
                    # later cannot make cached data look newly observed.
                    if [ "$before" = "$after" ]; then
                        printf '%s' "$resp" | jq -c --argjson scope "$after" \
                            --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
                            '{schema: 1, fetched_at: $at, quota_scope: $scope,
                              windows: {
                                five_hour: (.five_hour | {utilization, resets_at}),
                                seven_day: (.seven_day | {utilization, resets_at})
                              }}' > "$snapshot.tmp" 2>/dev/null \
                            && mv "$snapshot.tmp" "$snapshot"
                    else
                        rm -f "$snapshot" 2>/dev/null
                    fi
                fi
            fi
        ) >/dev/null 2>&1 &
        disown 2>/dev/null || true
        # The Codex snapshot rides the same cadence: nothing else on this machine
        # runs often enough to keep it fresh. codex-usage.py reads files Codex
        # already wrote and is free; it is optional and skipped when absent.
        if [ -x "$cfg/bin/codex-usage.py" ]; then
            "$cfg/bin/codex-usage.py" --quiet >/dev/null 2>&1 &
            disown 2>/dev/null || true
        fi
    fi
fi

if [ -z "$pct" ]; then
    printf '%s%s: …%s' "$GRAY" "$label" "$R"
    exit 0
fi

# If the cached reset already passed, the window rolled over: both the percentage
# and the time are stale, so show the whole segment as "…" until the background
# refresh lands, rather than a misleading old percentage.
if [ -n "$epoch" ] && [ "$(( epoch - now ))" -le 0 ]; then
    printf '%s%s: …%s' "$GRAY" "$label" "$R"
    exit 0
fi

if [ -n "$epoch" ]; then cd=$(countdown $(( epoch - now ))); else cd="?"; fi

printf '%s%s: %s%.1f%%%s / %s%s' \
    "$GRAY" "$label" "$(fill "$pct")" "$pct" "$GRAY" "$cd" "$R"
