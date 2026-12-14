# Godot C# Android export pitfalls (Godot 4.7 Mono)

Depth companion to `godot-csharp`.

## Before exporting to Android with C#

- `dotnet build` must return **0 errors**. Any duplicate class/property (e.g. two `.cs` files defining the same `partial class`, or generated source generator conflicts) blocks the `.NET` assembly generation and produces ".NET assemblies not found" on the device.
- Clean only `.godot/mono/temp/obj/` and `.godot/mono/temp/bin/`. **Never delete `android/build/`** — it contains the Gradle intermediates and merged assets that Godot's Android template needs.
- Keep `export_presets.cfg` settings for Mono Android:
  - `exclude_filter=""` (not `resources/*` — that excludes `.NET` assemblies)
  - `dotnet/embed_build_outputs=true`
  - `dotnet/include_scripts_content=true`
  - `dotnet/android_use_linux_bionic=true`
- Godot 4.7 targets `net8.0` for desktop but switches to `net9.0` for Android. **.NET 9 SDK** is required for Android exports; .NET 8 alone fails.

## Recovery if the APK crashes with ".NET assemblies not found"

1. `dotnet build` → must be 0 errors.
2. Verify `.godot/mono/temp/bin/Debug/` and `Release/` contain `.dll` files.
3. Verify `android/build/src/main/assets/mono/` exists and has `.dll` files after a failed export (do not remove it).
4. If the original working APK exists (`android/droneVSzone.apk`), install and run it directly: `adb install -r android/droneVSzone.apk`.
