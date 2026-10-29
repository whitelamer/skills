---
name: bash-linux
description: Essential patterns and operator syntax for Bash on Linux and macOS.
---

# Bash Linux Patterns Skill

This skill provides a concise reference for essential Bash operators and command chaining patterns used across Linux and macOS environments. It is designed to help developers write efficient one-liners and structured shell scripts.

## Core Capabilities

- **Command Chaining**: Mastering the use of `;`, `&&`, `||`, and `|` for flow control.
- **Operator Syntax**: Quick reference for sequential execution and conditional logic.
- **Linux/macOS Compatibility**: Patterns that work consistently across Unix-like systems.

## Key Patterns & Workflows

### 1. Command Execution Flow
- **Sequential (`;`)**: Run commands one after another regardless of success.
  `mkdir logs; cd logs`
- **Success-driven (`&&`)**: Run the next command only if the previous one succeeded (exit code 0).
  `git add . && git commit -m "update"`
- **Failure-driven (`||`)**: Run the next command only if the previous one failed.
  `grep "error" log.txt || echo "No errors found"`
- **Data Flow (`|`)**: Pass the output of one command as input to the next.
  `ps aux | grep "python"`

### 2. Practical Combinations
Combining operators for complex one-liners:
`mkdir -p build && cd build && cmake .. || echo "Build setup failed"`

## References
- Bash Manual: man bash
- GNU Bash Documentation: https://www.gnu.org/software/bash/manual/
