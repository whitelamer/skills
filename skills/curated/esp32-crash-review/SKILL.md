---
name: esp32-crash-review
description: Analyze ESP32 crash reports, Guru Meditation errors, and panic dumps to determine root cause.
---

# ESP32 Crash Review Skill

This skill provides a structured approach to diagnosing ESP32 crashes. It focuses on interpreting Guru Meditation errors, analyzing panic dumps, and identifying root causes in embedded firmware.

## Core Capabilities

- **Exception Analysis**: Identifying the type and source of exceptions from crash dumps.
- **Guru Meditation Errors**: Understanding the ESP-IDF specific crash reporting mechanism.
- **Root Cause Determination**: Mapping crash addresses and stack traces back to source code.
- **Reboot Loop Analysis**: Diagnosing devices that are stuck in a continuous crash-reboot cycle.

## Key Patterns & Workflows

### 1. Identifying Exception Types
The first step is always to identify the exception type from the crash dump:
- **IllegalInstruction**: The CPU attempted to execute an invalid opcode. Often caused by corruption or incorrect memory mapping.
- **LoadProhibited / StoreProhibited**: Accessing invalid memory addresses. Check pointers and buffer overflows.
- **IntegerDivideByZero**: A division by zero occurred. Check arithmetic operations.

### 2. Analyzing the Stack Trace
The stack trace shows the sequence of function calls leading up to the crash. Look for:
- The **Program Counter (PC)** value at the time of the crash.
- The **Backtrace** (list of function names and addresses).
- The **Last Call** before the crash to locate the faulty logic.

### 3. Handling Crash-Reboot Loops
If a device is stuck in a loop:
1. Read the crash dump from the serial monitor.
2. Identify if the crash address is the same in each loop (indicating a deterministic bug) or different (indicating memory corruption or heap corruption).
3. Check if the watchdog timer is triggering a reset; this may mask the underlying crash.

## References
- ESP-IDF Crash Handling: https://docs.espressif.com/projects/esp-idf/en/latest/esp32/api-guides/fatal-errors.html
- ESP32 Technical Reference Manual: https://www.espressif.com/sites/default/files/documentation/esp32_technical_reference_manual_en.pdf
