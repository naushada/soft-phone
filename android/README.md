# Android softphone

Behaviour is defined in [../SPEC.md](../SPEC.md). Kotlin, Jetpack Compose, minSdk 26, package `org.inmedia.softphone`.

Built so far: the settings screen (SPEC.md section 3b) with validation and saved settings (task 2), and registration with the status icon (task 3a). The app is only the UI: SIP and audio are done by our C++ `sip-client -a control`, which the app starts and talks to over pipes.

**The phone engine:** the `sip-client` for Android is built by `native/build.sh` (task 3b) and ships in the app as `libsip_client.so`. Without it the app shows "The phone engine stopped". Built for arm64-v8a so far; not yet run on a phone or emulator. The pipe code is tested against a fake client only.

- `sip/PipeEngine.kt`: starts the client, sends `ACCOUNT` when asked, turns `REGISTERED` / `REGISTER_FAILED <code>` into events, `QUIT` to stop.
- `sip/ControlProtocol.kt`: the line protocol. `sip/ClientConfig.kt`: the Lua config (no password in it).
- `sip/RegistrationController.kt`: the state shown by the icon. `ui/StatusIcon.kt`: slash, spinner, check, exclamation mark.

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

## The sip-client for Android (`native/`)

```bash
android/native/build.sh arm64-v8a        # then build the app: podman build --platform linux/amd64 android
```

`native/Dockerfile` cross-compiles, with the NDK r27c in Podman, everything the client needs, as static libraries: OpenSSL 3.0, libevent 2.1, Lua 5.4, mbedTLS 2.28, bctoolbox and oRTP 5.2.114, Sofia-SIP 1.13.17. It then clones the stun repository at the commit in `STUN_REF` (a build argument; the default is pinned in the Dockerfile) and builds the `sip-client` target. The result needs only Android system libraries (libc, libm, libdl, liblog, libz); the build fails if a library of ours is still dynamic. `build.sh` copies it to `app/src/main/jniLibs/<abi>/libsip_client.so`, which git ignores.

Changes to the libraries for Android, all in the Dockerfile and none in the stun repository: Sofia-SIP's `struct clone_args` is renamed (it clashes with a Linux kernel struct) and `__bswap_64` is mapped to the compiler built-in; bctoolbox gets the mbedTLS include path (its CMake only passes it to users) and is built static.

First run takes a long time (the NDK is x86_64 and runs emulated on an ARM Mac); later runs reuse the cached layers.

Verify on an emulator: create an arm64 AVD in Android Studio, then
`adb push app/src/main/jniLibs/arm64-v8a/libsip_client.so /data/local/tmp/sip-client`,
`adb shell chmod +x /data/local/tmp/sip-client`, and run it in control mode there.
