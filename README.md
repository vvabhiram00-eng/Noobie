# Particle Flowers (Flutter / Dart)

Pure-Dart particle flowers: 9,000 spring-driven points, drawn with `Canvas.drawRawPoints`.

- Drag: rotate (follows the finger, keeps momentum on release)
- Touch: pushes the petals aside; press and hold: burst
- Bottom bar: pick a flower (selects on touch-down, interruptible any time)

## Build the APK
Locally: `flutter create . --platforms=android && rm -rf test && flutter pub get && flutter build apk --release`
CI: push to GitHub; the **Build APK** workflow uploads `particle-flowers-apk` under Actions > run > Artifacts.
