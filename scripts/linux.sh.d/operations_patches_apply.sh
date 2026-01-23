#!/usr/bin/env bash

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
    
    # Verify that all patchlists and their patches are valid
    bu_verb "Verifying patchlists and their patches"
    ERROR=false
    
    for PATCHLIST in ${PATCHLISTS}; do
        if [ ! -f "${PATCHLIST}.txt" ]; then
            bu_error "Patchlist '${PATCHLIST}' could not be found"
            ERROR=true
            continue
        fi
        
        while IFS= read -r PATCH; do
            # Skip lines not containing patches
            [[ ! "${PATCH}" == *".patch" ]] && continue
            
            if [ ! -f "patches/${PATCH}" ]; then
                bu_error "Patch '${PATCH}' specified in patchlist '${PATCHLIST}' could not be found"
                ERROR=true
            fi
        done < "${PATCHLIST}.txt"
    done
    
    [ "${ERROR}" == "true" ] && exit 1
    
    # Change working directory to kernel source tree
    bu_cd "linux"
    
    # Reset patches (if already patched)
    [ -f ".patched" ] && ( cd ..; operation_patches_reset; )
    touch ".patched" || bu_crash "Failed to set patched bit"
}

function operation_patches_apply_interactive {
    _patch_prep "${*}"

    for PATCHLIST in ${PATCHLISTS}; do
        bu_info "Applying patch list '${PATCHLIST}'"

        # Read file into array 'PATCHES'
        # Do not pollute/overwrite/do anything with stdin
        mapfile -t PATCHES < "../${PATCHLIST}.txt"

        for PATCH in "${PATCHES[@]}"; do
            [[ ! "${PATCH}" == *".patch" ]] && continue
            
            bu_info "Applying patch '${PATCH}'"
            apply_patch_interactive "../patches/${PATCH}"
        done
    done
}

function operation_patches_apply {
    _patch_prep "${*}"

    local _UPDATED_PATCHES=()

    for PATCHLIST in ${PATCHLISTS}; do
        bu_info "Applying patch list '${PATCHLIST}'"
        
        while IFS= read -r PATCH; do
            # Skip lines not containing patches
            [[ ! "${PATCH}" == *".patch" ]] && continue
            
            bu_info "Applying patch '${PATCH}'"
            
            patch -sNp1 -i "../patches/${PATCH}" || true
        done < "../${PATCHLIST}.txt"
    done
}

function apply_patch_interactive() {
    local __patch_file="${1}"

    # This local function handles the logic of extracting the patch header,
    # capturing the current git state, and rewriting the patch file.
    _regenerate_patch() {
        local __patch_file="$1"
        local __header_file
        __header_file=$(mktemp)
        local __diff_start_line

        # 1. Find the line number where the code diff starts.
        #    look for the first occurrence of "diff --git" or "--- ".
        __diff_start_line=$(grep -n -m 1 -E "^diff --git|^--- " "${__patch_file}" | cut -d: -f1)

        # 2. Extract the header (metadata before the diff)
        if [ -n "${__diff_start_line}" ]; then
            head -n "$((__diff_start_line - 1))" "${__patch_file}" > "${__header_file}"
        else
            # Safety fallback: if no diff marker found, preserve the whole file
            # (though this case usually implies an empty or invalid patch)
            bu_info "No header was found for patch file: ${__patch_file}"
            cp "${__patch_file}" "${__header_file}"
        fi

        # 3. Combine Header + Current Git Diff -> Overwrite Patch File
        #    This "cleans" the patch of offsets, fuzz, or conflict markers.
        cat "${__header_file}" <(git diff) > "${__patch_file}"

        # Cleanup
        rm -f "${__header_file}"
    }
    # ----------------------------------

    local __applied=false

    while [ "${__applied}" = false ]; do
        local __output

        # 2. Try strict Git application first.
        # capture stderr to check for "offset" warnings.
        bu_verb "Trying automatic patching using Git"
        if __output=$(git apply --check "${__patch_file}" 2>&1); then
            # --- GIT SUCCESS ---
            git apply "${__patch_file}"

            # Check for offsets in the output
            if [[ "${__output}" == *"offset"* ]]; then
                bu_info "Patch applied with offsets. Refreshing patch file..."
                
                _regenerate_patch "${__patch_file}"
                
                _UPDATED_PATCHES+=("${__patch_file} (Offsets fixed)")
            fi

            git add .
            git commit -m "Applied: ${__patch_file}" --quiet
            __applied=true

        else
            # 3. Fallback to 'patch' utility
            bu_verb "Trying automatic patching using patch tool"

            # Try applying with patch --merge (handles fuzz and conflicts)
            if patch -p1 --merge -i "${__patch_file}"; then
                # --- PATCH SUCCESS ---
                bu_info "Patch applied successfully using 'patch' utility."
                bu_info "Regenerating patch file to be git-compatible..."

                _regenerate_patch "${__patch_file}"

                _UPDATED_PATCHES+=("${__patch_file} (Fuzz/Offsets fixed)")

                git add .
                git commit -m "Applied (via patch util): ${__patch_file}" --quiet
                __applied=true
            else
                # --- PATCH FAILURE (Conflicts) ---
                bu_error "Unable to apply patch automatically, please fix manually"

                local __files
                # Get list of modified files from git (worktree vs index)
                mapfile -t __files < <(git diff --name-only)

                bu_diag "Conflict markers added to: ${__files[*]}"

                bu_info "Press ENTER to open your editor or CTRL+C to abort"
                read -rs

                bu_verb "Opening editor to resolve conflicts..."

                # Open patch + failed files
                ${EDITOR:-"nano"} "${__patch_file}" "${__files[@]}"

                bu_info "Did you resolve all conflicts and saved the files [y/N)?"
                read -rp "> " __confirm
                if [[ "${__confirm}" =~ ^[Yy]$ ]]; then
                    bu_info "Regenerating patch file from manual changes..."

                    _regenerate_patch "${__patch_file}"
                    
                    # Cleanup .orig files left by the patch utility
                    find . -name "*.orig" -delete

                    _UPDATED_PATCHES+=("${__patch_file} (Manual resolution)")

                    git add .
                    git commit -m "Applied (Manual): ${__patch_file}" --quiet
                    __applied=true
                else
                    bu_verb "Resetting and retrying"
                    git reset --hard HEAD --quiet
                fi
            fi
        fi
    done
}
