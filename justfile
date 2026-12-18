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
