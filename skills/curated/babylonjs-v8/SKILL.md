---
name: babylonjs-v8
description: Specialized knowledge for Babylon.js 8, focusing on WebGPU/WebGL2, coordinate systems, and modular package management.
---

# Babylon.js 8 Skill

This skill provides expert guidance for the latest version of Babylon.js (v8), emphasizing the transition to WebGPU and the use of modular NPM packages for optimized web applications.

## Core Capabilities

- **Modern Rendering**: Implementing WebGPU and WebGL2 pipelines for high-performance 3D.
- **Modular Architecture**: Efficient use of `@babylonjs/core`, `@babylonjs/gui`, `@babylonjs/loaders`, and `@babylonjs/materials`.
- **Spatial Logic**: Mastering the left-handed coordinate system (X=right, Y=up, Z=forward) and radian-based rotations.
- **Debugging**: Integration and usage of `@babylonjs/inspector` for real-time scene analysis.

## Key Patterns & Workflows

### 1. Modular Package Setup
Avoid importing the entire library. Use specific packages to reduce bundle size:
- Core engine $\rightarrow$ `@babylonjs/core`
- UI elements $\rightarrow$ `@babylonjs/gui`
- Asset loading $\rightarrow$ `@babylonjs/loaders`

### 2. Coordinate System Reference
When positioning objects, remember the Babylon.js standard:
- **X-axis**: Positive is Right.
- **Y-axis**: Positive is Up.
- **Z-axis**: Positive is Forward (into the screen).

### 3. WebGPU Activation
To leverage the latest hardware acceleration in v8:
```javascript
const engine = new BABYLON.Engine(canvas, true, { 
    renderEngine: BABYLON.WebGPUEngine 
});
```

## References
- Babylon.js v8 Documentation: https://doc.babylonjs.com/
- Babylon.js GitHub: https://github.com/BabylonJS/Babylon.js
