#!/bin/bash
# Run with bash tests/vendor.sh. Replay SVN status after the workspace sync.
set -eu
cd "$(dirname "$0")/.."
script="$PWD/deploy.sh"
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT

run_action() (
    local scenario=$1
    export HOME="$sandbox/$scenario" GITHUB_WORKSPACE="$sandbox/$scenario/build"
    export SLUG=demo SKIP_ASSETS=true IGNORE_OTHER_FILES=false README_NAME=readme.txt
    export SVN_USERNAME=fixture SVN_PASSWORD=fixture ASSETS_DIR=.wordpress-org
    mkdir -p "$GITHUB_WORKSPACE"
    touch "$GITHUB_WORKSPACE/.distignore"

    # The missing case represents a sync that removed all of trunk/vendor.
    rsync() {
        if [[ $1 == -rc && $scenario == changed ]]; then
            mkdir -p trunk/vendor/composer
            touch trunk/vendor/autoload.php
        fi
    }
    svn() {
        case "$1" in
            checkout) mkdir -p "$SVN_DIR/trunk" ;;
            update|status) return 0 ;;
            stat)
                if [[ $scenario == missing ]]; then
                    echo "!       trunk/vendor"
                elif [[ $scenario == changed && ${2:-} == trunk/vendor/* ]]; then
                    echo "M       $2"
                fi
                ;;
            revert)
                echo "revert ${!#}"
                [[ -d trunk/vendor ]] || return 42
                ;;
            *) echo "Unexpected SVN command $1" >&2; return 99 ;;
        esac
    }
    # shellcheck source=deploy.sh
    source "$script"
)

set +e
output=$(run_action missing)
status=$?
set -e
[[ $status == 1 && $output == *"Other files have been modified"* && $output != *"revert trunk/"* ]]

output=$(run_action changed)
[[ $output == *"revert trunk/vendor/composer"* && $output == *"revert trunk/vendor/autoload.php"* ]]
[[ $output == *"Nothing to deploy!"* ]]

output=$(run_action absent)
[[ $output == *"Nothing to deploy!"* && $output != *"revert trunk/"* ]]
