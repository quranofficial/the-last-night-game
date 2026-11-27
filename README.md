# THE LAST NIGHT — شەوی دوایین

A Godot 4 first-person 3D story-survival prototype set in a fictional Kurdish mountain village.

## Current prototype
- First-person camera and movement
- Keyboard controls for desktop
- Basic mobile touch movement/look input
- Flashlight toggle
- Procedurally generated village blockout with stone-house silhouettes, a central lane, ridge shapes and a simple objective HUD
- Android export preset and GitHub Actions workflow

## Build an Android APK
1. Open the **Actions** tab.
2. Select **Build THE LAST NIGHT APK**.
3. Press **Run workflow** on the `main` branch.
4. When the workflow finishes, download the artifact named **THE-LAST-NIGHT-Android-APK**.

A push to `main` that changes game source or export settings also triggers a build.

## Controls
- WASD: move
- Mouse: look
- Shift: run
- F: flashlight
- Android: drag on the left half to move and drag on the right half to look

## Important status
This is an early playable prototype/blockout, not a finished professional game. It does not yet contain final realistic character models, animation, voice acting, combat, complete missions, save/load, or a complete story. The Android export also requires the Godot Android export templates and Android SDK included in the build environment. Check the Actions run for the actual build result.

## Target
Android phones, with performance tuning planned for devices such as Samsung Galaxy A14.
