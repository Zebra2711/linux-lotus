#!/usr/bin/env bash

# Prep the patch lists and reset the repo if it has already been patched
function _patch_prep {
    # Check if kernel source tree is present
    if [ ! -d "linux/.git" ]; then
        bu_error "Kernel source tree not present.\nPlease execute 'download' first"
        exit 1
    fi
    
    # Create patchlist
    PATCHLISTS="${*}"
    [ -z "${PATCHLISTS}" ] && PATCHLISTS="${TACHYON_PATCHLISTS//.txt/}"
    
    bu_verb "Using patchlists: ${PATCHLISTS// /, }"

    # Removed patch and patchlist verification logic.
    # Code inside _execute_patch_logic handles
    # missing files correctly
    
    # Change working directory to kernel source tree
    bu_cd "linux"
    
    # Reset patches (if already patched)
    [ -f ".patched" ] && ( cd ..; operation_patches_reset; )
    touch ".patched" || bu_crash "Failed to set patched bit"
}

# keep track of patches that were updated
_UPDATED_PATCHES=()

function _git_temp_init() {
    _info "Initializing temporary git repository for patch management..."
    git init
    git config user.email "tachyon@space" && git config user.name "Interactive Patcher"
    git add .
    git commit -m "Initial commit of vanilla sources" --quiet
}

# Unified internal logic handler
# Strategy A: basic
# Collecting all patches, applying them using patch -sNp1
# Errors are ignored.
# Strategy B: interactive.
# Advanced patch application with git + patch fallback,
# interactive conflict resolution with patch writeback,
# and patch self updates when fuzz or offsets had to be
# updated or changed.
function _execute_patch_logic {
    local mode="${1}"
    local apply_func="apply_patch_${mode}"
    shift 1 # Shift off the mode, pass remaining args to prep

    _patch_prep "${*}"

    # Interactive Mode: Initialize Git
    if [[ "${mode}" == "interactive" ]] && [ ! -d ".git" ]; then
        _git_temp_init
    fi

    # Unified Loop
    for PATCHLIST in ${PATCHLISTS}; do
        bu_info "Patch list start: '${PATCHLIST}'"

        if [ ! -f "../${PATCHLIST}.txt" ]; then
            bu_error "Missing patchlist file: ${PATCHLIST}.txt" && \
            exit 1
        fi

        # Read lines into array 'patches', stripping trailing newlines
        mapfile -t patches < "../${PATCHLIST}.txt"

        for PATCH in "${patches[@]}"; do
            # Skip lines not containing patches and comments
            [[ ! "${PATCH}" == *".patch" ]] && continue
            [[ ${PATCH} == '#'* ]] && continue

            bu_info "Applying patch '${PATCH}'"

            ${apply_func} "../patches/${PATCH}"
        done
        bu_info "Patch list end: '${PATCHLIST}'"
    done

    # Interactive Mode: Post-op reporting
    if [[ "${mode}" == "interactive" ]] && [ ${#_UPDATED_PATCHES[@]} -gt 0 ]; then
        bu_info "---------------------------------------------------"
        bu_info "The following patches were updated in-place:"
        for item in "${_UPDATED_PATCHES[@]}"; do
            bu_info "  -> ${item}"
        done
        bu_info "---------------------------------------------------"
    fi
}

function apply_patch_basic() {
    patch -sNp1 -i "../patches/${1}" || bu_error "Failed to apply '${1}'"
}

# Helper function to stage files and cleanup .orig
function _stage_patch_files() {
    local __all_files=("$@")

    # Filter out .orig files
    local __files_to_add=()
    for f in "${__all_files[@]}"; do
        [[ "${f}" != *.orig ]] && __files_to_add+=("${f}")
    done

    # Stage the real files
    [[ ${#__files_to_add[@]} -gt 0 ]] && git add "${__files_to_add[@]}"

    # Clean up .orig files
    find . -name "*.orig" -delete
}

# use a simple state-machine-like method here
# try to apply using 'git am' which is very strict.
# if that fails - use 'patch' and refresh the patch.
# if that fails too - manual resolution and patch refresh
function apply_patch_interactive() {
    local __patch_file="${1}"
    local __state="TRY_GIT_AM"

    while [[ "${__state}" != "DONE" ]]; do
        case "${__state}" in
            TRY_GIT_AM)
                bu_verb "State: TRY_GIT_AM"
                if git am "${__patch_file}" >/dev/null 2>&1; then
                    bu_verb "git am: success"
                    __state="DONE"
                else
                    git am --abort >/dev/null 2>&1 || true
                    bu_verb "git am: failed, moving to TRY_PATCH"
                    __state="TRY_PATCH"
                fi
                ;;

            TRY_PATCH)
                bu_verb "State: TRY_PATCH"
                if patch -p1 --merge -i "${__patch_file}" 2>/dev/null; then
                    bu_info "patch: success"

                    # Get modified files
                    local __modified_files
                    mapfile -t __modified_files < <(
                        git diff --name-only
                        git ls-files --others --exclude-standard
                    )

                    _stage_patch_files "${__modified_files[@]}"
                    _regenerate_patch_from_staged "${__patch_file}"
                    _UPDATED_PATCHES+=("${__patch_file} (Applied via patch)")

                    git commit -m "Applied: ${__patch_file}" --quiet
                    __state="DONE"
                else
                    bu_error "patch: conflicts detected"
                    __state="MANUAL_RESOLVE"
                fi
                ;;

            MANUAL_RESOLVE)
                bu_verb "State: MANUAL_RESOLVE"

                local __conflict_files
                mapfile -t __conflict_files < <(
                    git diff --name-only
                    git ls-files --others --exclude-standard
                )

                bu_diag "Files with conflicts: ${__conflict_files[*]}"
                bu_info "Press ENTER to open editor or CTRL+C to abort"
                read -rs

                ${EDITOR:-nano} "${__patch_file}" "${__conflict_files[@]}"

                bu_info "Resolved all conflicts? [y/N]"
                read -rp "> " __confirm

                if [[ "${__confirm}" =~ ^[Yy]$ ]]; then
                    _stage_patch_files "${__conflict_files[@]}"

                    # Extract full commit message
                    local __author __msg_file
                    __author=$(grep -m 1 "^From: " "${__patch_file}" | sed 's/^From: //')
                    __msg_file=$(mktemp)

                    grep -m 1 "^Subject: " "${__patch_file}" | sed 's/^Subject: \(\[PATCH[^]]*\] \)\?//' > "${__msg_file}"
                    local __in_body=false
                    while IFS= read -r line; do
                        if [[ "${line}" =~ ^Subject: ]]; then
                            __in_body=true
                            continue
                        fi
                        if ${__in_body}; then
                            [[ "${line}" =~ ^---($|[[:space:]]) ]] && break
                            [[ "${line}" =~ ^diff\ --git ]] && break
                            echo "${line}"
                        fi
                    done < "${__patch_file}" >> "${__msg_file}"

                    if [[ -n "${__author}" ]]; then
                        git commit -F "${__msg_file}" --author="${__author}" --quiet 2>/dev/null || \
                        git commit -F "${__msg_file}" --quiet
                    else
                        git commit -F "${__msg_file}" --quiet
                    fi

                    rm -f "${__msg_file}"

                    git format-patch -1 --stdout > "${__patch_file}"
                    _UPDATED_PATCHES+=("${__patch_file} (Manual resolution)")
                    __state="DONE"
                else
                    bu_verb "User declined, resetting and retrying from TRY_PATCH"
                    git reset --hard HEAD --quiet
                    __state="TRY_PATCH"
                fi
                ;;
        esac
    done
}

# Helper function to regenerate patch from staged changes only
function _regenerate_patch_from_staged() {
    local __patch_file="${1}"
    local __temp_file
    __temp_file=$(mktemp)

    # Find separator line in original patch
    local __separator_line
    __separator_line=$(grep -n -m 1 -E "^---($| )" "${__patch_file}" | cut -d: -f1)

    if [ -n "${__separator_line}" ]; then
        # Preserve commit message
        head -n "$((__separator_line - 1))" "${__patch_file}" > "${__temp_file}"
        echo "---" >> "${__temp_file}"

        # Generate fresh diffstat from staged changes only
        git diff --cached --stat >> "${__temp_file}"
        echo "" >> "${__temp_file}"
    else
        # Fallback: find first diff line
        local __diff_start
        __diff_start=$(grep -n -m 1 "^diff --git" "${__patch_file}" | cut -d: -f1)

        if [ -n "${__diff_start}" ]; then
            head -n "$((__diff_start - 1))" "${__patch_file}" > "${__temp_file}"
        else
            : > "${__temp_file}"  # Empty file if no header found
        fi
    fi

    # Append only the staged diff (not all working tree changes)
    git diff --cached >> "${__temp_file}"

    mv "${__temp_file}" "${__patch_file}"
}

# Advanced patch application
function operation_patches_apply_interactive {
    _execute_patch_logic "interactive" "${@}"
}

# Basic patch application
function operation_patches_apply {
    _execute_patch_logic "basic" "${@}"
}
