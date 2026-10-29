---
name: babylonjs-engine
description: Babylon.js Game Engine skill for professional 3D game development and advanced rendering.
---

# Babylon.js Engine Skill

This skill provides expert knowledge for developing high-performance 3D applications and games using the Babylon.js engine. It covers everything from basic scene setup to advanced physics simulations and PBR rendering.

## Core Capabilities

- **Scene Architecture**: Designing efficient scene graphs, managing cameras, and optimizing rendering loops.
- **Mesh & Geometry**: Creating complex meshes, using the Mesh Builder, and implementing custom vertex/fragment shaders.
- **Materials & Lighting**: Implementing PBR (Physically Based Rendering), advanced lighting setups, and environment maps.
- **Physics Simulations**: Integrating physics engines (Havok, Ammo.js, Cannon.js) for realistic collisions and dynamics.
- **Game Logic**: Implementing game loops, state management, and interactive event systems.
- **Optimization**: Texture compression, LOD (Level of Detail) management, and draw call reduction.

## Key Patterns & Workflows

### 1. Scene Initialization
Always follow a structured initialization sequence:
1. Engine creation (`ENG = new BABYLON.Engine(canvas, true)`)
2. Scene creation (`scene = new BABYLON.Scene(engine)`)
3. Camera and Light setup
4. Asset loading (using `SceneLoader`)

### 2. Asset Pipeline
- Prefer `.glb` or `.gltf` for 3D models.
- Use the Babylon.js Inspector for real-time debugging of the scene graph and materials.

### 3. Performance Optimization
- Use `FreezeWorldMatrix` for static objects.
- Implement `InstancedMesh` for repetitive objects to reduce draw calls.
- Optimize textures using KTX2 or Basis Universal.

## Common Commands (Conceptual)
- `/babylonjs-engine-scene_generator`: Generates a complete boilerplate for a new 3D scene.
- `/babylonjs-engine-mesh_builder`: Creates specific geometric shapes with predefined properties.

## References
- Official Documentation: https://doc.babylonjs.com/
- Babylon.js Playground: https://playground.babylonjs.com/
