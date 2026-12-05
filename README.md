# OniCore 7.3.2

Premium Android system tools for Xiaomi, Redmi and POCO devices running MIUI / HyperOS.

## Version 7.3.2
- Deep violet default theme and updated application version metadata.
- Preserves the existing tool catalog and adds a separate Advanced section.
- Adds a dedicated diagnostic-code reference page; codes are placed in the dialer and are never called automatically.
- Adds a confirmation- and privilege-gated System UI restart command.
- Native device information includes model, manufacturer, build, Android release, security patch, RAM and supported ABIs.
- Unknown or unavailable activities now return failure instead of silently opening generic Android Settings.
- GitHub Actions builds the release APK with Gradle and uploads the actual APK output.

## Important compatibility notes
Android and MIUI / HyperOS expose different activities on different models and releases. An entry that has no exact supported activity reports that it could not be launched; it does not pretend that a generic Settings page is the requested feature. Device support dates and maximum future Android versions are not guessed because they require a verified model-specific support database.

## Build
Open the project with Flutter 3.x and run `flutter pub get`. The GitHub Actions workflow uses Java 17 and the Gradle wrapper to build `:app:assembleRelease`.

## Authorization
Shizuku and Root access are optional elevated authorization paths. Standard Android settings activities may open without them. Restarting System UI requires a privileged shell and explicit confirmation.


## Debloater (7.3.2)

The Debloater screen lists installed packages and classifies them using a conservative, built-in package list:

- **Safe**: known optional packages and user-installed apps.
- **Medium risk**: known system packages whose removal can disable related features.
- **Not checked**: unknown system packages absent from the built-in database; shown separately and accompanied by an explicit warning.
- **Do not remove**: core services and connectivity/media dependencies that can disable important device features.
- **Bootloop risk**: Android framework, System UI, launcher, Settings, telephony and permission/package installer components. These entries are locked against removal in OniCore.

Removal is performed with `pm uninstall -k --user 0 PACKAGE_NAME` through an authorized Shizuku shell or Root. This uninstalls the package for Android user 0; it does not erase the APK from the read-only system partition. Restore uses `cmd package install-existing --user 0 PACKAGE_NAME`. A restore may not recover app data on every firmware.

Package risk is device- and firmware-dependent. The built-in labels are conservative guidance, not a guarantee; Xiaomi/Redmi/POCO variants can have different dependencies. Unknown system packages are never automatically marked safe. The release APK in this workflow is signed with the Android debug key for testing/sideloading; configure a private release keystore before public production distribution. Back up important data before changing system packages.
