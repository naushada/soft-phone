# Android softphone

Behaviour is defined in [../SPEC.md](../SPEC.md). Kotlin, Jetpack Compose, minSdk 26, package `org.inmedia.softphone`.

Built so far (task 2): the settings screen (SPEC.md section 3b) with validation and saved settings. No networking, no registration yet.

- `settings/Validator.kt`: the field rules of the spec.
- `settings/SettingsViewModel.kt`: the switch stays off while a field is invalid; errors show for touched fields; saved when the app stops.
- `settings/SecretBox.kt`: the two passwords are encrypted with an Android Keystore key (AES-GCM) before they reach `SharedPreferences`; other fields are stored plain. Backup is off (`allowBackup=false`, extraction rules).

## Build and test

Never on the host; in a container (installs the SDK, runs the unit tests, builds the debug APK):

```bash
podman build --platform linux/amd64 android
```

amd64 because the Android build tools are not published for Linux on ARM. On an Apple-silicon Mac this runs emulated: the **first** build took about 80 minutes; later builds reuse the cached SDK layers and only the last step repeats. `gradle.properties` holds the JVM settings that keep the emulated build from crashing.

To get the APK out: `podman create --name sp softphone-android && podman cp sp:/app/app/build/outputs/apk/debug/app-debug.apk . && podman rm sp`.
