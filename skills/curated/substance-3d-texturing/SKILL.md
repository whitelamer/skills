---
name: substance-3d-texturing
description: PBR texture creation and web-optimized export workflows using Substance 3D Painter.
---

# Substance 3D Texturing Skill

This skill covers the end-to-end pipeline for creating high-quality PBR (Physically Based Rendering) textures in Substance 3D Painter and exporting them for web and real-time 3D engines.

## Core Capabilities

- **PBR Material Authoring**: Creating realistic materials using the metallic/roughness workflow.
- **Web-Optimized Export**: Generating compressed texture maps (Base Color, Metallic, Roughness, Normal, AO) for glTF, Three.js, and Babylon.js.
- **Batch Automation**: Using the Substance 3D Python API for automated batch processing and pipeline integration.
- **Performance Optimization**: Applying texture compression and LOD (Level of Detail) strategies for real-time rendering.

## Key Patterns & Workflows

### 1. PBR Material Workflow
The standard PBR workflow relies on these core texture channels:
- **Base Color**: The raw color of the material (without lighting influence).
- **Metallic**: Defines which parts of the material are metal (reflective) vs. dielectric (non-reflective).
- **Roughness**: Defines the surface smoothness (black = smooth/mirror-like, white = rough/diffuse).
- **Normal Map**: Adds surface detail without increasing polygon count.
- **Ambient Occlusion (AO)**: Simulates the shadowing in crevices.

### 2. Web Export Strategy
For web applications, always export textures in compressed formats:
- **Format**: KTX2 or Basis Universal for best browser compatibility.
- **Resolution**: 1K or 2K textures are usually sufficient for web; 4K should be used sparingly.
- **Channel Packing**: Pack Metallic and Roughness into separate channels of a single texture to reduce draw calls.

### 3. Python Batch Automation
Use the Substance 3D Python API to automate repetitive tasks:
- Batch exporting all materials in a project to a specific preset.
- Applying consistent compression settings across an entire library.
- Integrating with CI/CD pipelines for automated asset builds.

## References
- Substance 3D Documentation: https://substance3d.adobe.com/
- glTF 2.0 Specification: https://github.com/KhronosGroup/glTF
