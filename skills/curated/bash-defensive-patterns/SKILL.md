---
name: bash-defensive-patterns
description: Comprehensive guidance for writing production-ready Bash scripts using defensive programming techniques and safety best practices.
---

# Bash Defensive Patterns Skill

This skill focuses on transforming fragile shell scripts into robust, production-ready automation tools. It emphasizes "defensive programming"—the practice of anticipating failures and handling them gracefully before they cause system damage.

## Core Capabilities

- **Safety First**: Implementing strict modes (`set -euo pipefail`) to catch errors early.
- **Error Handling**: Creating robust error trapping and cleanup mechanisms using `trap`.
- **Input Validation**: Sanitizing and validating all external inputs to prevent injection and unexpected behavior.
- **Reliability**: Using safe alternatives to common pitfalls (e.g., `[[ ]]` instead of `[ ]`, quoting all variables).
- **Maintainability**: Structuring scripts with functions, local variables, and clear logging.

## Key Patterns & Workflows

### 1. The "Strict Mode" Boilerplate
Every production script should start with:
```bash
#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
```
- `-e`: Exit immediately if a command exits with a non-zero status.
- `-u`: Treat unset variables as an error.
- `-o pipefail`: Return the exit code of the last command in the pipe that failed.

### 2. Graceful Cleanup
Using `trap` to ensure temporary files are removed and locks are released regardless of how the script exits:
```bash
cleanup() {
    rm -rf "$TMP_DIR"
    echo "Cleanup complete."
}
trap cleanup EXIT
```

### 3. Safe Variable Expansion
Always quote variables to prevent word splitting and globbing:
- **Bad**: `rm $FILE`
- **Good**: `rm "$FILE"`

## References
- Bash Hackers Wiki: https://wiki.bash-hackers.org/
- Google Shell Style Guide: https://google.github.io/styleguide/shellguide.html
