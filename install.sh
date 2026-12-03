#!/bin/sh
set -eu

install_arena() {
    os=$(uname -s)
    arch=$(uname -m)
    case "$os" in
        Darwin)
            platform=apple-darwin
            # Use the native build even from a shell running under Rosetta.
            if [ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ]; then
                arch=arm64
            fi
            ;;
        Linux) platform=unknown-linux-gnu ;;
        *)
            printf 'arena: unsupported operating system: %s\n' "$os" >&2
            exit 1
            ;;
    esac
    case "$arch" in
        arm64|aarch64) arch=aarch64 ;;
        x86_64) ;;
        *)
            printf 'arena: unsupported architecture: %s\n' "$arch" >&2
            exit 1
            ;;
    esac

    cli=arena-$arch-$platform
    tui=arena-tui-$arch-$platform
    release=https://github.com/nickypro/arena-infra-rs/releases/latest/download
    install_dir="$HOME/arena"

    mkdir -p "$install_dir"
    staging=$(mktemp -d "$install_dir/.arena-install.XXXXXX")
    trap 'rm -rf "$staging"' EXIT
    trap 'exit 1' HUP INT TERM

    for file in "$cli" "$tui" config.env.example SHA256SUMS; do
        printf 'Downloading %s\n' "$file"
        curl -fsSL "$release/$file" -o "$staging/$file"
    done
    cd "$staging"

    if ! awk -v cli="$cli" -v tui="$tui" '
        $2 == cli || $2 == tui || $2 == "config.env.example" {
            if (NF != 2 || length($1) != 64 || $1 !~ /^[[:xdigit:]]+$/) malformed = 1
            printf "%s  %s\n", $1, $2
            count[$2]++
        }
        END {
            if (malformed || count[cli] != 1 || count[tui] != 1 || count["config.env.example"] != 1)
                exit 1
        }
    ' SHA256SUMS > sums; then
        printf 'arena: SHA256SUMS must list one valid digest for each of the three downloads\n' >&2
        exit 1
    fi
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -c sums
    else
        sha256sum -c sums
    fi

    chmod +x "$cli" "$tui"
    "./$cli" --version
    for file in arena arena-tui config.env.example; do
        if [ -d "$install_dir/$file" ]; then
            printf 'arena: expected a file, found a directory: %s\n' "$install_dir/$file" >&2
            exit 1
        fi
    done
    mv -f "$cli" "$install_dir/arena"
    mv -f "$tui" "$install_dir/arena-tui"
    mv -f config.env.example "$install_dir/config.env.example"
    printf 'Installed in %s\n' "$install_dir"
}

install_arena
