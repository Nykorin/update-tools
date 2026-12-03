# shellcheck shell=bash
# load.sh: loads every shared library, in order (the managers from
# lib/managers/, common-manager.sh first); load_module (modes.sh) loads the
# mode's own module from lib/modules/ later. All of them are required: a
# missing one stops update-tools with bash's "No such file" error. LIB_DIR
# follows symlinks, so update-tools can be linked on its own.
LIB_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

# shellcheck source=lib/progress.sh
source "$LIB_DIR/progress.sh" || exit 1
# shellcheck source=lib/log.sh
source "$LIB_DIR/log.sh" || exit 1
# shellcheck source=lib/cli.sh
source "$LIB_DIR/cli.sh" || exit 1
# shellcheck source=lib/help.sh
source "$LIB_DIR/help.sh" || exit 1
# shellcheck source=lib/cfg.sh
source "$LIB_DIR/cfg.sh" || exit 1
# shellcheck source=lib/files.sh
source "$LIB_DIR/files.sh" || exit 1
# shellcheck source=lib/managers/common-manager.sh
source "$LIB_DIR/managers/common-manager.sh" || exit 1
# shellcheck source=lib/managers/github.sh
source "$LIB_DIR/managers/github.sh" || exit 1
# shellcheck source=lib/managers/gitlab.sh
source "$LIB_DIR/managers/gitlab.sh" || exit 1
# shellcheck source=lib/managers/forgejo.sh
source "$LIB_DIR/managers/forgejo.sh" || exit 1
# shellcheck source=lib/managers/static.sh
source "$LIB_DIR/managers/static.sh" || exit 1
# shellcheck source=lib/managers/dirlist.sh
source "$LIB_DIR/managers/dirlist.sh" || exit 1
# shellcheck source=lib/managers/dateprobe.sh
source "$LIB_DIR/managers/dateprobe.sh" || exit 1
# shellcheck source=lib/managers/jsonfeed.sh
source "$LIB_DIR/managers/jsonfeed.sh" || exit 1
# shellcheck source=lib/run.sh
source "$LIB_DIR/run.sh" || exit 1
# shellcheck source=lib/modes.sh
source "$LIB_DIR/modes.sh" || exit 1
# shellcheck source=lib/items.sh
source "$LIB_DIR/items.sh" || exit 1
# shellcheck source=lib/main.sh
source "$LIB_DIR/main.sh" || exit 1
# shellcheck source=lib/make.sh
source "$LIB_DIR/make.sh" || exit 1
# shellcheck source=lib/make-tui.sh
source "$LIB_DIR/make-tui.sh" || exit 1
# shellcheck source=lib/menu.sh
source "$LIB_DIR/menu.sh" || exit 1
