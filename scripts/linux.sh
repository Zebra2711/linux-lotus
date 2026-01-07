#!/usr/bin/env bash
# shellcheck disable=SC1090 disable=SC1091


# Strict mode
set -euo pipefail


# Source bashutils
if [ ! -f "$(basename "$(dirname "${0}")")/bashutils/bashutils.sh" ]; then
    echo ":: Error: 'bashutils.sh' is missing."
    echo "          Did you forget to 'git submodule update --init --recursive'?"
    exit 1
fi

source "$(basename "$(dirname "${0}")")/bashutils/bashutils.sh"


# Verify that script is working in patchset source tree
if [ "${PWD}" != "$(realpath "$(dirname "${0}")/..")" ]; then
    bu_error "Script wasn't executed in Tachyon patchset source tree"
    exit 1
fi


# Source metadata & extensions
source "metadata" || bu_crash "Failed to source metadata"

for FILE in "$(dirname "${0}")/$(basename "${0}").d/"*".sh"; do
    source "${FILE}" || bu_crash "Failed to source extension '${FILE}'"
done


# Select operation to execute
OPERATION="${1:-""}"
shift || true

case "${OPERATION}" in
    "help"|"--help"|"-h")           operation_help                      "${@}" ;;
    "download")                     operation_download                  "${@}" ;;
    "patches-apply")                operation_patches_apply             "${@}" ;;
    "patches-apply-interactive")    operation_patches_apply_interactive "${@}" ;;
    "patches-reset")                operation_patches_reset             "${@}" ;;
    "")
        bu_error "No operation was specified.\nTry 'help' for a list of all operations."
        exit 1
        ;;
    *)
        bu_error "Invalid operation '${OPERATION}'\nTry 'help' for a list of all operations."
        exit 1
        ;;
esac
