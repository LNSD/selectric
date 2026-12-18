# Display available commands and their descriptions (default target)
default:
    @just --list


## Workspace management

# Install the dependencies from the lockfile (pnpm install --frozen-lockfile)
[group: 'workspace']
install *EXTRA_FLAGS:
    pnpm install --frozen-lockfile {{EXTRA_FLAGS}}

# Remove the dependencies and the build output (node_modules, .expo, dist)
[group: 'workspace']
clean:
    rm -rf node_modules .expo dist


## Code formatting and linting

alias format := fmt

# Format the code and organize imports (biome check --write)
[group: 'format']
fmt:
    pnpm exec biome check --write --linter-enabled=false .

alias format-check := fmt-check

# Check the code format (biome check, formatter and import order only)
[group: 'format']
fmt-check:
    pnpm exec biome check --linter-enabled=false .

# Format specific files (biome check --write <files>)
[group: 'format']
fmt-file +FILES:
    pnpm exec biome check --write --linter-enabled=false {{FILES}}


## Check

# Type-check the code (tsc --noEmit)
[group: 'check']
check *EXTRA_FLAGS:
    pnpm exec tsc --noEmit {{EXTRA_FLAGS}}

# Lint the code (biome lint)
[group: 'check']
lint *EXTRA_FLAGS:
    pnpm exec biome lint {{EXTRA_FLAGS}} .

# Check the dependencies against the Expo SDK's expected versions (expo install --check)
[group: 'check']
check-deps:
    pnpm exec expo install --check

# Bundle the app for every platform, as a smoke check that it builds (expo export)
[group: 'check']
export *EXTRA_FLAGS:
    pnpm exec expo export --platform all {{EXTRA_FLAGS}}


## Docs

LORECRAFT_VERSION := "0.4.0"

# Check the documents and skills against their specs (lorecraft check)
[group: 'docs']
check-docs *EXTRA_FLAGS:
    @echo "📚 Checking documents and skills..."
    uvx lorecraft@{{LORECRAFT_VERSION}} check {{EXTRA_FLAGS}}


## Test

# Run the TypeScript and Effect tests (vitest run)
[group: 'test']
test *EXTRA_FLAGS:
    pnpm exec vitest run {{EXTRA_FLAGS}}

# Render the real Expo Router screens in the React Native test renderer (jest)
[group: 'test']
[script('bash')]
[positional-arguments]
test-mobile *EXTRA_FLAGS:
    set -euo pipefail
    mkdir -p .expo
    pnpm exec jest --runInBand --json --outputFile=.expo/jest-results.json "$@"
    # Jest exits 0 when a filter matches nothing; a run that executed no test is not a pass.
    node -e 'const r = require("./.expo/jest-results.json"); if (r.numPassedTests + r.numFailedTests === 0) { console.error("test-mobile: no test ran"); process.exit(1); }'

# Run the gates and both suites on every save, or once with --once
[group: 'test']
mobile-loop *FLAGS:
    node scripts/mobile-loop.ts {{FLAGS}}


## Android

# Report whether this host can build, emulate and reach a device, with remedies (Android shell)
[group: 'android']
android-doctor:
    #!/usr/bin/env bash
    # Reports whether this host can build the Android app, run an emulator, and reach a
    # physical device, and what to do about each gap. It reads the host and never changes it.
    #
    # Exit status: 1 when the toolchain cannot build the app, 0 otherwise. A missing
    # emulator or device is reported, not failed: a build needs neither, and a physical
    # device needs no KVM.
    set -uo pipefail

    MIN_FREE_GIB=15
    toolchain_ok=1
    emulator_ok=1
    device_ready=0

    section() { printf '\n== %s\n' "$1"; }
    ok() { printf '  ok    %s\n' "$1"; }
    info() { printf '  info  %s\n' "$1"; }
    warn() { printf '  warn  %s\n' "$1"; }
    fail() {
      printf '  FAIL  %s\n' "$1"
      toolchain_ok=0
    }
    fix() { printf '        -> %s\n' "$1"; }

    # --- Toolchain --------------------------------------------------------------------------

    section "Toolchain"
    if [[ -z "${ANDROID_HOME:-}" || -z "${JAVA_HOME:-}" ]]; then
      fail "ANDROID_HOME or JAVA_HOME is unset: not in the Android shell"
      fix "run: nix develop .#android -c just android-doctor"
      exit 1
    fi

    for tool in java adb emulator avdmanager sdkmanager maestro node pnpm; do
      path=$(command -v "$tool") || {
        fail "$tool not on PATH"
        continue
      }
      case "$path" in
      /nix/store/*) ok "$tool: $path" ;;
      *) warn "$tool resolves outside the Nix store: $path" ;;
      esac
    done

    java_version=$("$JAVA_HOME/bin/java" -version 2>&1 | head -n 1)
    java_major=$(sed -nE 's/.*version "([0-9]+).*/\1/p' <<<"$java_version")
    info "JAVA_HOME=$JAVA_HOME ($java_version)"
    info "ANDROID_HOME=$ANDROID_HOME"
    info "ANDROID_NDK_ROOT=${ANDROID_NDK_ROOT:-unset}"
    info "adb: $(adb version 2>/dev/null | head -n 1)"
    info "emulator: $(emulator -version 2>/dev/null | head -n 1)"
    info "maestro: $(MAESTRO_CLI_NO_ANALYTICS=1 maestro --version 2>/dev/null | tail -n 1)"
    info "node: $(node --version), pnpm: $(pnpm --version)"

    if [[ -w "$ANDROID_HOME" ]]; then
      warn "the SDK at $ANDROID_HOME is writable; expected it read-only in the Nix store"
    fi
    android_user_home=${ANDROID_USER_HOME:-$HOME/.android}
    gradle_home=${GRADLE_USER_HOME:-$HOME/.gradle}
    for dir in "$android_user_home" "$gradle_home"; do
      probe=$dir
      while [[ ! -e "$probe" ]]; do probe=$(dirname "$probe"); done
      if [[ -w "$probe" ]]; then
        ok "writable user cache: $dir"
      else
        fail "user cache $dir is not writable (nearest existing: $probe)"
      fi
    done

    # --- Compatibility with the checked-in React Native --------------------------------------

    section "Compatibility with the checked-in React Native and Expo"
    rn=node_modules/react-native
    if [[ ! -f "$rn/package.json" ]]; then
      fail "node_modules is missing, so the required SDK versions are unknown"
      fix "run: nix develop .#android -c just install"
    else
      rn_version=$(node -p "require('./$rn/package.json').version")
      expo_version=$(node -p "require('./node_modules/expo/package.json').version")
      info "react-native $rn_version, expo $expo_version"

      toml_value() { sed -nE "s/^$1 = \"([^\"]+)\"/\1/p" "$rn/gradle/libs.versions.toml"; }
      compile_sdk=$(toml_value compileSdk)
      target_sdk=$(toml_value targetSdk)
      build_tools=$(toml_value buildTools)
      ndk=$(toml_value ndkVersion)
      cmake=$(sed -nE 's/.*getenv\("CMAKE_VERSION"\) \?: "([^"]+)".*/\1/p' "$rn/ReactAndroid/build.gradle.kts")
      java_toolchain=$(sed -nE 's/^ *jvmToolchain\(([0-9]+)\).*/\1/p' "$rn/ReactAndroid/build.gradle.kts")
      info "React Native asks for compileSdk $compile_sdk, targetSdk $target_sdk, build-tools $build_tools, NDK $ndk, CMake $cmake, JDK $java_toolchain"

      # Takes a label and candidate paths; passes when any of them is a directory.
      require_dir() {
        local label=$1 path
        shift
        for path in "$@"; do
          if [[ -d "$path" ]]; then
            ok "$label: $path"
            return
          fi
        done
        fail "$label missing from $ANDROID_HOME"
        fix "align the versions in flake.nix with $rn/gradle/libs.versions.toml"
      }
      # Platforms from API 37 on are named android-37.0; accept either form.
      require_dir "platform $compile_sdk" "$ANDROID_HOME/platforms/android-$compile_sdk" "$ANDROID_HOME/platforms/android-$compile_sdk.0"
      require_dir "build-tools $build_tools" "$ANDROID_HOME/build-tools/$build_tools"
      require_dir "NDK $ndk" "$ANDROID_HOME/ndk/$ndk"
      require_dir "CMake $cmake" "$ANDROID_HOME/cmake/$cmake"
      require_dir "x86_64 system image" "$ANDROID_HOME"/system-images/android-*/*/x86_64

      if [[ "$java_major" == "$java_toolchain" ]]; then
        ok "JDK $java_major matches the React Native toolchain"
      else
        fail "JDK $java_major, but React Native builds with JDK $java_toolchain"
      fi

      # Gradle 9 runs on JDK 17 and newer. The app's wrapper comes from Expo's template at
      # prebuild time; the React Native Gradle plugin's wrapper is the version it is built with.
      plugin=$(node -p "require('path').dirname(require.resolve('@react-native/gradle-plugin/package.json', { paths: [require.resolve('react-native/package.json')] }))" 2>/dev/null)
      wrapper="$plugin/gradle/wrapper/gradle-wrapper.properties"
      if [[ -f android/gradle/wrapper/gradle-wrapper.properties ]]; then
        wrapper=android/gradle/wrapper/gradle-wrapper.properties
      fi
      gradle=$(sed -nE 's/.*gradle-([0-9.]+)-(bin|all)\.zip/\1/p' "$wrapper" 2>/dev/null)
      if [[ -z "$gradle" ]]; then
        warn "no Gradle wrapper found to check against JDK $java_major"
      elif [[ "${gradle%%.*}" -ge 9 && "$java_major" -lt 17 ]]; then
        fail "Gradle $gradle needs JDK 17 or newer, the shell has $java_major"
      else
        ok "Gradle $gradle runs on JDK $java_major (from $wrapper)"
      fi
    fi

    # --- Disk space -------------------------------------------------------------------------

    section "Disk space"
    for dir in "$PWD" "$HOME"; do
      free_kib=$(df -Pk "$dir" | awk 'NR == 2 { print $4 }')
      free_gib=$((free_kib / 1024 / 1024))
      if [[ "$free_gib" -ge "$MIN_FREE_GIB" ]]; then
        ok "$free_gib GiB free for $dir"
      else
        warn "$free_gib GiB free for $dir; a Gradle build and an emulator need about $MIN_FREE_GIB GiB"
        fix "free space on that filesystem, or point GRADLE_USER_HOME and ANDROID_USER_HOME elsewhere"
        emulator_ok=0
      fi
    done

    # --- Emulator acceleration --------------------------------------------------------------

    section "Emulator acceleration (needed for an emulator, not for a build or a physical device)"
    if ! grep -qE '\b(vmx|svm)\b' /proc/cpuinfo; then
      warn "the CPU reports no hardware virtualization (vmx or svm)"
      fix "enable VT-x or AMD-V in the firmware settings, or use a physical device"
      emulator_ok=0
    elif [[ ! -e /dev/kvm ]]; then
      warn "/dev/kvm does not exist: the KVM module is not loaded"
      fix "load it as root (modprobe kvm_intel or kvm_amd), or use a physical device"
      emulator_ok=0
    elif [[ ! -r /dev/kvm || ! -w /dev/kvm ]]; then
      # shellcheck disable=SC2012
      warn "/dev/kvm exists but $(id -un) cannot open it ($(ls -l /dev/kvm | awk '{ print $1, $3, $4 }'))"
      fix "ask an administrator to add you to its group, e.g. sudo usermod -aG $(stat -c %G /dev/kvm) $(id -un), then log in again"
      emulator_ok=0
    else
      ok "/dev/kvm is usable"
    fi

    # --- Devices ----------------------------------------------------------------------------

    section "Devices (needed to install or test, not to build)"
    devices=$(adb devices 2>/dev/null | tail -n +2 | sed '/^$/d')
    if [[ -z "$devices" ]]; then
      info "no device or emulator attached"
    else
      while read -r serial state; do
        case "$state" in
        device)
          ok "$serial is ready"
          device_ready=1
          ;;
        unauthorized)
          warn "$serial is unauthorized"
          fix "unlock the device and accept the USB debugging prompt for this computer"
          ;;
        offline)
          warn "$serial is offline"
          fix "reconnect the cable or restart the emulator"
          ;;
        *) warn "$serial is $state" ;;
        esac
      done <<<"$devices"
    fi

    # --- Summary ----------------------------------------------------------------------------

    section "Summary"
    if [[ "$toolchain_ok" == 1 ]]; then ok "build: ready"; else fail "build: not ready, see above"; fi
    if [[ "$emulator_ok" == 1 ]]; then ok "emulator: ready"; else warn "emulator: unavailable, see above"; fi
    if [[ "$device_ready" == 1 ]]; then
      ok "device: at least one ready"
    else
      info "device: none ready"
    fi
    [[ "$toolchain_ok" == 1 ]]


## Commits

GITLINT_CONFIG := ".github/gitlint"

# Lint the messages of the commits in a range against the commit format (gitlint)
[group: 'commits']
check-commit-msg RANGE="origin/main..HEAD" *EXTRA_FLAGS:
    #!/usr/bin/env bash
    set -e # Exit on error

    # Check if gitlint is installed
    if ! command -v "gitlint" &> /dev/null; then
        >&2 echo "=============================================================="
        >&2 echo "Required command 'gitlint' not available ❌"
        >&2 echo ""
        >&2 echo "Run this recipe in the dev shell, which provides gitlint"
        >&2 echo "  nix develop -c just check-commit-msg"
        >&2 echo "=============================================================="
        exit 1
    fi

    echo "📝 Checking commit messages..."
    gitlint --config {{GITLINT_CONFIG}} --commits {{RANGE}} {{EXTRA_FLAGS}}


## Misc

PRECOMMIT_CONFIG := ".github/pre-commit-config.yaml"
PRECOMMIT_DEFAULT_HOOKS := "pre-commit commit-msg pre-push"

# Install Git hooks
[group: 'misc']
install-git-hooks HOOKS=PRECOMMIT_DEFAULT_HOOKS:
    #!/usr/bin/env bash
    set -e # Exit on error

    # Check if pre-commit is installed
    if ! command -v "pre-commit" &> /dev/null; then
        >&2 echo "=============================================================="
        >&2 echo "Required command 'pre-commit' not available ❌"
        >&2 echo ""
        >&2 echo "Run this recipe in the dev shell, which provides pre-commit"
        >&2 echo "  nix develop -c just install-git-hooks"
        >&2 echo "=============================================================="
        exit 1
    fi

    # Install all Git hooks (see PRECOMMIT_HOOKS for default hooks)
    pre-commit install --config {{PRECOMMIT_CONFIG}} {{replace_regex(HOOKS, "\\s*([a-z-]+)\\s*", "--hook-type $1 ")}}

# Remove Git hooks
[group: 'misc']
remove-git-hooks HOOKS=PRECOMMIT_DEFAULT_HOOKS:
    #!/usr/bin/env bash
    set -e # Exit on error

    # Check if pre-commit is installed
    if ! command -v "pre-commit" &> /dev/null; then
        >&2 echo "=============================================================="
        >&2 echo "Required command 'pre-commit' not available ❌"
        >&2 echo ""
        >&2 echo "Run this recipe in the dev shell, which provides pre-commit"
        >&2 echo "  nix develop -c just remove-git-hooks"
        >&2 echo "=============================================================="
        exit 1
    fi

    # Remove all Git hooks (see PRECOMMIT_HOOKS for default hooks)
    pre-commit uninstall --config {{PRECOMMIT_CONFIG}} {{replace_regex(HOOKS, "\\s*([a-z-]+)\\s*", "--hook-type $1 ")}}
