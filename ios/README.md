# iOS softphone

SwiftUI app. Behaviour is defined in [../SPEC.md](../SPEC.md). The SIP client is not
a separate program here: iOS cannot start one, so the stun repo's `sip_phone` library
(`library/`) is linked into the app and runs the client on a thread. `LibraryEngine`
talks to it with the same line protocol as the Android app's `PipeEngine`.

## Build and test (needs a Mac with Xcode and `brew install xcodegen`)

```sh
./get-library.sh     # builds SipPhone.xcframework in the stun repo (STUN_DIR, default ../../stun)
xcodegen generate    # makes SoftPhone.xcodeproj from project.yml (not in git)
xcodebuild -project SoftPhone.xcodeproj -scheme SoftPhone \
    -destination 'platform=iOS Simulator,name=iPhone 17' test
```

`LibraryEngineTests` runs the real client in the test process against a small fake
registrar and checks REGISTERED and a clean stop.

## What is done

Settings screen (SPEC.md 3b), status icon, registration through the client library;
the password in the Keychain, never in the config file or the saved settings.
Next: peer list, then call and disconnect.
