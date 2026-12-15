# Repository Guidelines

## Project Structure

RunnerBay manages self-hosted GitHub Actions runners from macOS. Start with `src/cli.sh` for argument parsing and command dispatch. Shared GitHub, inventory, and runner logic lives in `src/github.sh`, `src/inventory.sh`, and `src/runners.sh`. Keep VM-specific operations in `src/providers/` under OrbStack (Linux), Tart (macOS), or UTM (Windows). The latter two providers are experimental.

Edit `src/workflows.py` for changes to how `--ajustar` rewrites workflow YAML. See `docs/architecture.md` for the system design and `docs/` for platform and troubleshooting guides.

## Build and Local Development

Run commands from the repository root.

- `bash build.sh` bundles the Bash modules and Python helper into `runnerbay.sh`, checks Bash syntax, and updates the SHA-256 digest in `install.sh`. Rebuild after editing `src/` and commit both generated changes together.
- `bash runnerbay.sh --help` previews the CLI without provisioning a VM. Running without arguments can register a runner for the current repository.
- `bash install.sh` installs the local build into `~/.local/bin/runnerbay` and configures the shell PATH.

## Coding Style

Keep shell code compatible with macOS Bash 3.2. Use two spaces for Bash indentation, four for Python, and `snake_case` for functions. Quote shell expansions and reuse `fail` and `log` for diagnostics. Keep CLI messages and documentation in Portuguese. Workflow editing requires Python 3.8 or newer.

## Testing

Run both Bash suites after rebuilding.

- `bash tests/smoke.sh` checks build reproducibility, installation, and CLI behavior using a temporary home and commands from `tests/mocks/`.
- `bash tests/workflows.sh` exercises YAML edits in a temporary Git repository using `tests/fixtures/jobs.yml`.

Extend the relevant suite for each behavior change. For workflow changes, include examples that should change and examples that must remain untouched, including files with local edits.

## Commits and Pull Requests

Follow recent history with a type, optional scope, and short Portuguese summary, such as `fix(cli): validar argumentos antes do registro`. In the PR, describe the behavior change, link relevant issues, and list the checks run. Distinguish mock results from tests on real VMs and identify the OS and architecture tested.
