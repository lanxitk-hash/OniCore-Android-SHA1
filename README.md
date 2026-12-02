# OniCore 1.0.0

Flutter Android app for Xiaomi / Redmi / POCO devices running MIUI or HyperOS. Includes a searchable system-tool catalog, favorites, device card, appearance settings, Shizuku permission gate, root authorization check, Kotlin Android settings bridge, launcher icon and GitHub Actions APK workflow.

## Compatibility
- Android 8.0 (API 26)+ baseline.
- Designed for MIUI and HyperOS. Exact settings screens depend on model, region, Android release and OEM firmware.
- Unavailable OEM features are not guaranteed. Some catalog entries intentionally open the nearest standard Android settings page; some advanced entries need later device-specific integration.
- Samsung-only controls are excluded from Xiaomi catalog.

## Build locally
```bash
flutter pub get
flutter build apk --release
```

## GitHub build
Push the repository to GitHub. The workflow runs on pushes to `main`, or manually from **Actions → Build OniCore APK → Run workflow**. Download artifact **OniCore-APK**.

## Access
The first screen requests either Shizuku permission or Root authorization. Shizuku must be installed and running. Root must be provided by a root manager such as Magisk or KernelSU. Elevated access is not used to silently alter protected settings. Each privileged feature must be implemented and tested individually.

## Important engineering note
This archive is a complete project source baseline and a working app shell/catalog, not a claim that every OEM-only feature works on every Xiaomi device. Android intentionally restricts many operations (IMEI access, modem band changes, bootloader operations, charge bypass, restricted activities). These are listed only where a safe settings route exists or require explicit device-specific implementation. Validate the first GitHub Actions build and test on the target phone before distribution.
