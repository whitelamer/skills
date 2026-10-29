---
name: code-review-facilitator
description: Systematic code review for microcontroller projects with static analysis for Arduino/embedded code.
---

# Code Review Facilitator Skill

This skill provides structured code review procedures for embedded/microcontroller projects. It emphasizes static analysis to detect common bugs before deployment to hardware.

## Core Capabilities

- **Static Analysis**: Automated detection of 15+ common Arduino/embedded issues via `scripts/analyze_code.py`.
- **Microcontroller Reviews**: Systematic evaluation of embedded C/C++ and Arduino sketches.
- **Batch Processing**: Running analysis on entire directories of sketches or firmware files.
- **Safety Patterns**: Identifying memory issues, pin conflicts, and runtime errors common in embedded environments.

## Key Patterns & Workflows

### 1. Static Analysis Command
Run the bundled analyzer on a sketch:
```bash
uv run --no-project scripts/analyze_code.py sketch.ino
```
This scans for issues such as uninitialized variables, incorrect pin assignments, missing error handling, and potential memory leaks.

### 2. Review Process
When reviewing embedded code:
- Check for proper initialization of peripherals.
- Verify that all pins used are correctly defined and not conflicting.
- Ensure error conditions (e.g., sensor failure) are handled gracefully.
- Review timing loops and interrupt service routines for safety.

## References
- Repository: https://github.com/wedsamuel1230/embedded-engineering-skills
