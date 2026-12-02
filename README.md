# FreeFire Godot BR (Godot 4.7 Mobile)

A 3D Free Fire–style Battle Royale built on Godot 4.7 (`Mobile` renderer + `Jolt Physics`) based on `gdquest-demos/godot-4-3d-third-person-controller`, customized for Android mobile play and automated APK builds via GitHub Actions.

## Features Included
- **Switchable 3D Characters (`HeroRig`)**: Play as **Wonder Woman**, **Michelle**, **Tactical Operative (`rpm.glb`)**, or **GDbot**, with attached 3D guns (`AK47`, `UMP`, `GROZA`, `M1887`, `KAR98K`, `DEAGLE`).
- **Battle Royale Match Loop (`BattleRoyaleManager`)**:
  - 4-stage shrinking cyan Safe Zone wall with outside-zone damage warnings.
  - 7 patrolling & combat-capable 3D AI Raiders (`BrRaider`) plus island enemies.
  - Grounded vehicles (`car_sports`, `car_suv`), bonfire/palm landmarks, and floating weapon/armor/medkit loot pickups (`BrLootPickup`).
- **Android Touch & HUD (`MobileHud`)**:
  - Multi-touch virtual thumbstick (left), swipe camera look (right), **FIRE** (hold), **SCOPE** (2.2x sniper zoom on Kar98k), **JUMP**, **RELOAD**, **GUN ⇄**, **HEAL**, live **Radar**, and **BOOYAH / ELIMINATED** match screens.

## How to Run or Build the APK

### Option 1 — Build `.apk` Automatically on GitHub (No PC Required)
1. Initialize git and push `freefire-godot/` to a GitHub repository (branch `main` or `master`):
   ```bash
   git init && git add . && git commit -m "Initial FreeFire Godot BR"
   ```
2. Open **GitHub → Actions → Build Android APK**.
3. Workflow `.github/workflows/android-apk.yml` uses `barichello/godot-ci:4.7.2` to import assets and export `builds/android/freefire-godot.apk`.
4. Download the `freefire-godot-android-apk` artifact zip from the workflow run and install the `.apk` on your phone.

### Option 2 — Open Directly on Your Phone (Godot 4 Android Editor)
1. Install the official **Godot Engine (4.7+)** Android app from Google Play or GitHub Releases.
2. Copy or import `freefire-godot/project.godot` inside Godot on Android and press **Play**.
3. To export APKs directly on your phone inside Godot Android Editor, install **GABE (`android-editor-buildenv-app`)**.
