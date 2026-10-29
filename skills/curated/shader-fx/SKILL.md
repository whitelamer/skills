---
name: shader-fx
description: GPU-accelerated shader effects framework on Babylon.js with composable graph-based post-processing.
---

# Shader FX Skill

This skill covers the `shader-fx` framework: a composable, graph-based system for real-time post-processing effects and GPU computations, built on top of Babylon.js.

## Core Capabilities

- **Graph-Based Effects**: Build complex post-processing pipelines by composing individual shader nodes.
- **Cross-API Support**: Works with both WebGPU (WGSL shaders) and WebGL (GLSL shaders).
- **Real-Time Processing**: Apply effects such as bloom, motion blur, color grading, and custom filters directly on the GPU.
- **Babylon.js Integration**: Designed to work seamlessly with Babylon.js engine and scene graphs.

## Key Patterns & Workflows

### 1. Choosing the Subpath
The framework provides two access paths depending on the rendering backend:
- `babylon` subpath: For WebGPU, using WGSL shader code.
- `babylonGL` subpath: For WebGL, using GLSL shader code.

### 2. Composing Effects
Instead of writing monolithic shaders, compose them as nodes in a graph. This allows for:
- Reusability of individual effects (e.g., a bloom node can be reused in multiple scenes).
- Easier maintenance and debugging.
- Dynamic effect chains based on scene conditions.

### 3. GPU Computation
Use the framework for non-rendering GPU tasks (e.g., physics calculations, data processing) by leveraging the same shader graph infrastructure.

## References
- Babylon.js Documentation: https://doc.babylonjs.com/
- Smithery AI: https://smithery.ai/
