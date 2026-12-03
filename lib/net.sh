# shellcheck shell=bash
# net.sh: network timeouts, for the managers' requests and the downloads. Each
# manager's own requests are in lib/managers/. Loaded by load.sh.

# A server that accepts the connection and then never answers would hang a run.
# Small requests get a hard limit; downloads only fail when they stall, so a
# big ISO on a slow line still finishes.
# shellcheck disable=SC2034  # used by the managers, ISOs and make
CURL_META=(--connect-timeout 20 --max-time 120)
# shellcheck disable=SC2034  # used by the updaters' download lines
CURL_DL=(--connect-timeout 20 --speed-limit 1024 --speed-time 60)
