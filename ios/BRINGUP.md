# iOS bring-up log

The steps taken to get the iOS app from nothing to registering and listing peers,
in order, with what went wrong and how it was fixed. New steps are added at the end.
No device addresses, serials or passwords belong here.

## Design

- iOS apps cannot start a child process, so the SIP client cannot run as a program
  (Android does that). The stun repo's `sip_phone` library (`library/`) runs
  `sip-client -a control` on a thread inside the app. The UI talks to it over two
  descriptors with the same line protocol as Android (`ControlProtocol`).
- Everything the client needs is built static for iOS: OpenSSL, libevent, Lua, mbedTLS,
  bctoolbox, oRTP, Sofia-SIP. iOS cannot be built in a Linux container, so this step
  runs Apple's compilers on the Mac (an agreed exception to "build in Podman").

## 1. The machine

1. Mac with Xcode (Xcode 27, iOS 27 SDK, iPhone simulators): check with
   `xcodebuild -version`, `xcrun simctl list devices available`.
2. `brew install pkgconf xcodegen` (plus cmake, autoconf, automake, libtool, which were
   already there). `pkgconf` finds the libraries the script builds; `xcodegen` makes the
   Xcode project from `project.yml`.

## 2. The library for iOS (stun repo, `library/`)

1. Made the client usable as a library: the config loading moved out of `main.cpp` into
   `config_loader`; `library/` has the C API (`sip_phone_start`, `_command_fd`, `_event_fd`,
   `_stop`) and a test. `library/Dockerfile` builds and tests it on Linux.
2. `library/ios/build.sh [iphonesimulator|iphoneos|xcframework]` builds the seven
   libraries, then `sip_phone`, and packs them into one `libsipphone.a` per platform and an
   `SipPhone.xcframework`. Each library is built once (stamp files); `ONLY="sofia"` reruns
   chosen steps; the `sip_phone` step always runs.

Problems met, in order, and the fixes (all in `build.sh` unless noted):

| Problem | Fix |
|---|---|
| OpenSSL: `no-apps` is not an option in 3.0 | removed it; build only `build_libs` |
| configure: "C compiler cannot create executables" (the shell's Homebrew llvm flags leaked in) | `unset CPPFLAGS CFLAGS CXXFLAGS CPATH LIBRARY_PATH SDKROOT` at the top |
| bctoolbox: its iOS-only framework target fails to link a shared library | skip that target |
| Sofia-SIP: `netdb.h` / `sys/socket.h` not found at configure | pass the SDK flags as `CPPFLAGS` too |
| Sofia-SIP: `struct addrinfo` incompatible definitions (C23 default) | `-std=gnu11` |
| Sofia-SIP: SystemConfiguration calls "not available on iOS" | switch off the macOS-only network-change code in `su_os_nw.c`; the file's own stub remains |
| Whole stun CMake project: "no BUNDLE DESTINATION" for an executable | `-DCMAKE_MACOSX_BUNDLE=OFF` |
| miniaudio: AVFoundation headers are Objective-C | compile `audio_device.cpp` as Objective-C++ and link AVFoundation/Foundation, only when `CMAKE_SYSTEM_NAME` is iOS (`modules/sip/audio/CMakeLists.txt`) |
| Lua `os.execute`: `system()` is unavailable on iOS | patch the iOS copy: it fails, and `os.execute()` reports no shell |
| App would die with SIGPIPE writing to a stopped client | `F_SETNOSIGPIPE` on the library's pipes; the app also ignores SIGPIPE |
| A changed `sip_phone` source was not rebuilt (step stamp) | the `sip_phone` step is no longer stamped |

Run it: `library/ios/build.sh xcframework` (about 5 minutes the first time, seconds after).

## 3. The app (`soft-phone/ios`)

1. `./get-library.sh` copies `SipPhone.xcframework` into `Frameworks/` (not in git).
2. `project.yml` (XcodeGen): iOS 16, links the xcframework plus `-lc++ -lz` and the
   AVFoundation, AudioToolbox, CoreAudio, Foundation frameworks; a bridging header includes
   `sip_phone.h`. `xcodegen generate` makes `SoftPhone.xcodeproj` (not in git).
3. Ported the Android logic to Swift, file for file: `AccountSettings`, `Validator`,
   `SettingsStore` (Keychain for the two passwords), `SettingsModel`, `ControlProtocol`,
   `Registration`, `ClientConfig`, `RegistrationController`. New: `LibraryEngine` (the
   library instead of a process).
4. `LibraryEngine`: one reader thread owns the client. It polls the event descriptor,
   splits lines, answers `NEED_ACCOUNT` with `ACCOUNT`, and on stop sends `QUIT`, waits for
   the end of file (forced after 3.5 s) and then calls `sip_phone_stop`. A lock keeps
   writes from meeting a freed descriptor. Before each start the app deletes the client's
   saved login so the Keychain stays the only home of the password.
5. UI: `StatusIcon` (drawn: slash, spinner, check, exclamation mark), `SettingsView`,
   `MainView`.

## 4. Checking it

`xcodebuild -project SoftPhone.xcodeproj -scheme SoftPhone -destination 'platform=iOS Simulator,name=iPhone 17' test`

- Unit tests: protocol parsing, validator, config (no password in it), registration
  controller, peer list parsing and model.
- `LibraryEngineTests.testRegistersThenStopsCleanly`: the real client library in the test
  process against a small fake registrar (the client sends short header names `v: f: t: i:
  m:`, so a fake must read those). Checks REGISTERED and a clean stop.
- Two opt-in tests against the real server. They read a test account and the peer list
  login from files under `~/.sip` on the Mac at run time (never copied into the repo,
  never printed) and skip themselves when the files are missing. One registers (401
  challenge, digest login, REGISTERED, logout); the other fetches the list over HTTPS with
  the basic login and checks it is non-empty and leaves the user out.

## 5. Peer list

`Peer` parses `sip:user@host:port Name` lines; `URLSessionPeerFetcher` sends the basic
login at once and maps 401/403, other codes and network failures to a message;
`PeerListModel` leaves out the user's own address, refreshes every 15 s while the view is
on screen (`.task`, cancelled when it goes away), and keeps the last list, greyed, with an
error line when a fetch fails. Only https addresses are fetched.

## Next

Call and Disconnect (CALL, HANGUP and the call events), then the audio session
(`playAndRecord`, microphone permission), then incoming calls, then a device build and the
invite-code enrolment.
