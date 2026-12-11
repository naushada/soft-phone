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

## 6. Call and Disconnect

- `ControlProtocol` gained `RINGING`, `CONNECTED`, `ENDED <reason>` and the lines `CALL <uri>`
  (refused in the app if the address has a space or control byte) and `HANGUP`.
- `SipEngine` got `callListener`, `call(_:)`, `hangup()`. A plain `ERROR` line used to mean
  "the engine stopped"; while a CALL is outstanding the engine now sends it to the call
  (for example "already in a call") instead of marking registration failed.
- `CallController` is the call state machine: calling, ringing, connected (with the start time
  for the running clock), ending, failed (stays until dismissed). One call at a time. Normal ends
  (`hung up`, `cancelled`, `peer hung up`) close the panel; anything else shows a reason
  (`486` Busy, `480` Not available, `404` Not found, `408` No answer, ...).
- Audio: before CALL the app asks for the microphone and activates an `AVAudioSession`
  (`playAndRecord`, `voiceChat`); no permission means no call and a message; it is
  deactivated when the call ends. A hang-up while the permission is still being asked sends
  nothing.
- UI: `CallPanel` above the list (status, red Disconnect, Dismiss after a failure) and a Call
  button on each row, disabled during a call.
- Tests: the state machine with a fake engine and audio. `LiveCallTests` (opt-in, same
  `~/.sip` files, skipped without them) registers the test account, takes the first online
  peer from the real list, calls it, hangs up as soon as it rings, and checks the states:
  `calling > ringing > ending > idle`. That phone rings for a moment, so it runs only when asked for:
  `TEST_RUNNER_SOFTPHONE_LIVE_CALL=1 xcodebuild ... test -only-testing:SoftPhoneTests/LiveCallTests`.
  (It once ran with every full test run and rang a desk phone each time; now it is skipped.)
- Not covered yet: audio over a real call on a device (the simulator test hangs up on ring).

## 7. Incoming calls

- `INCOMING <uri> [name]` is parsed (the name may hold spaces; it is shown as text only).
  `answer()` and `decline()` send `ANSWER` and `DECLINE`.
- `CallController` has two more states: incoming (rings until answered or declined) and
  answering (Answer pressed, waiting for the microphone). Answer asks for the microphone first;
  without it the call is declined and the user is told. Disconnect while it rings declines.
  If the caller gives up (`caller cancelled`, `not answered`) the panel shows "Missed call"
  until dismissed. A second incoming call during a call never reaches the app (the client
  answers 486).
- UI: `IncomingCallView`, a full-screen cover with the caller's name, Decline and Answer.
- Only while the app is open: a suspended iPhone would need push (PushKit and CallKit and a
  gateway next to Kamailio), out of scope for v1.

## 8. Looking at the screens

`DemoMode` (debug builds only, compiled out of release) runs the app against a pretend server
with made-up people, so a screen can be looked at, or photographed, with no network and no
account. Launch with `-demo <scene>`; scenes: `main`, `settings`, `calling`, `connected`,
`busy`, `incoming`, `missed`.

```sh
xcodebuild -project SoftPhone.xcodeproj -scheme SoftPhone -destination 'platform=iOS Simulator,name=iPhone 17' \
    -derivedDataPath build build
xcrun simctl boot "iPhone 17"
xcrun simctl install "iPhone 17" build/Build/Products/Debug-iphonesimulator/SoftPhone.app
xcrun simctl launch "iPhone 17" org.inmedia.softphone -demo incoming
xcrun simctl io "iPhone 17" screenshot incoming.png
```

The screenshots below were taken this way (names and server are made up).

| Registered, list | Settings | Calling |
|---|---|---|
| ![main](docs/screens/main.png) | ![settings](docs/screens/settings.png) | ![calling](docs/screens/calling.png) |

| Connected | Busy | Incoming | Missed |
|---|---|---|---|
| ![connected](docs/screens/connected.png) | ![busy](docs/screens/busy.png) | ![incoming](docs/screens/incoming.png) | ![missed](docs/screens/missed.png) |

Seeing the screens found one fault: a filled field in Settings showed only its value with no
label, so the labels now sit above the fields.

## 9. Mute and speaker

The client has no mute command, and changing the shared C++ was not needed:

- Speaker: `AVAudioSession.overrideOutputAudioPort(.speaker)` (back to the earpiece with `.none`).
- Mute: `AVAudioApplication.setInputMuted`, which silences the microphone for the whole app, so
  the client sends silence. It needs iOS 17; on iOS 16 the Mute button is hidden (`canMute`).
- Both buttons show only while a call is connected. `CallController` resets them when the call
  ends, so the next call starts unmuted on the earpiece and the system mute is released.
- Tests use a fake audio object (the toggles, only-while-connected, reset at the end). Whether
  the far side really hears silence needs a real call on a device.

## 10. Running on a real iPhone

What it took, in order. Team ids, device ids and passwords are not written here.

1. A Mac with Xcode, an Apple ID signed in under Xcode > Settings > Accounts (a free account
   works for your own phone), and the phone on a cable, unlocked, with "Trust This Computer".
2. Developer Mode on the phone: Settings > Privacy & Security > Developer Mode, restart, then
   confirm "Turn On" after the restart. Until then Xcode says "Enable Developer Mode" and
   cannot install anything. `xcrun devicectl list devices` shows the phone as connected;
   `xcrun devicectl device info details --device <id>` shows "Developer Mode Status: Enabled".
3. Signing: with `DEVELOPMENT_TEAM=<your team id>` on the command line (not saved in the
   project) and `-allowProvisioningUpdates`, Xcode makes the provisioning profile itself.
   `xcodebuild -project SoftPhone.xcodeproj -scheme SoftPhone -destination 'id=<device id>'
   -allowProvisioningUpdates DEVELOPMENT_TEAM=<team> build`.
   Problem: `errSecInternalComponent` at CodeSign. The signing key sits in the login keychain
   and a command-line session may not use it until the key is allowed for Apple's tools. Fix:
   run once from Xcode with the phone chosen as the destination, and answer the keychain
   question with "Always Allow" (or `security set-key-partition-list -S apple-tool:,apple: -s`
   in Terminal, which needs the keychain password). Check it works with a `codesign --sign` of
   a scratch copy of any binary.
4. Install and start: `xcrun devicectl device install app --device <id> SoftPhone.app`, then
   `xcrun devicectl device process launch --device <id> org.inmedia.softphone`. The first launch
   fails with "profile has not been explicitly trusted" until the phone trusts the developer:
   Settings > General > VPN & Device Management > the Apple Development entry with your own
   Apple ID > Trust. Add `--console --terminate-existing` to see the app's output (the client's
   log lines) in the terminal.
5. Problem: the status stayed "Registering..." on the phone although it worked in the simulator
   and the server answered the Mac. Cause: Sofia-SIP finds its DNS servers in `/etc/resolv.conf`,
   which an iOS app does not have, so no host name resolved (the simulator reads the Mac's file,
   which hid it). Fix, two parts:
   - stun: the client has an optional `resolv_conf` setting (the `SRESTAG_RESOLV_CONF` tag); the
     test runs a small DNS server on port 53 and calls a made-up host name (skips without root).
   - app: `DnsServers.c` reads the phone's DNS servers with libresolv (`-lresolv`), `LibraryEngine`
     writes them to `resolv.conf` in the app folder before each start (public servers if none
     are found) and the config names that file.
   After this the log shows `401 challenge: sending credentials` and the status turns green.
6. Problem found on the phone: with the fields filled in there was no obvious way to apply
   them (the switch or the back arrow did it). Settings now has an **OK** button: with all fields
   valid it saves, switches registration on and closes; otherwise it shows what is wrong.

Lesson: a simulator shares the Mac's network setup, so DNS, firewalls and the local network
are only really tested on a phone.

## 11. Peer list without a second password

On the phone the list was empty because the server protects it with a login of its own that the
hand-made test account does not have. Two changes:

- Server (stun repo, `server/enrol/sip_logins.py`): `/auth/list` accepts any SIP account's
  user name and password besides a device's own list login. It compares `md5(user:domain:password)`
  with the `ha1` from `kamctl db show subscriber` (cached 30 s), with the same limits per address.
  Tests with stand-in tables; to be tried against the real Kamailio (README, "Peer list with the
  SIP login"). It needs the new files on the VPS and a restart of `softphone-enrol`.
- App: the list address defaults to `/device/peers.txt` and the fetch uses the SIP login. The two
  "Peer list" fields stay in Advanced, for a list with a login of its own (the shared
  `/peers.txt` works that way and is what to use until the VPS has the new check).
- A refused list now says so instead of showing an empty list.

Also on the phone: the password fields got Show/Hide and a Done button above the keyboard.

## 12. First real calls: what was found

- **Peer list on the phone:** needs a list login until the new server check is installed. The
  keyboard did not appear for the password field in Settings > Advanced (user name was fine); the
  phone was given the login at launch with a debug-only hook instead (environment variables of
  `devicectl process launch`, read in `AppModel`, never logged).
- **Registration 503 / 408 after a call:** the server answered normally from the Mac (OPTIONS over
  UDP and TCP); the phone recovered after the app was relaunched. An internet scanner (user agent
  `pplsip`, fake extensions) was also hitting the SIP port: harmless (every request gets 407) but it
  fills captures; filter it out of `tcpdump` with `not host <address>`.
- **No audio from the iPhone:** the media summary in the log (`sent`, `received`, `capture_dry`) showed
  the iPhone sent a full packet stream; the Mute button was always drawn crossed out and iOS keeps its
  own microphone mute across apps. The button now shows its state and each call clears the system mute.
- **No ringback:** the client plays nothing before the answer, so the app plays a 425 Hz tone
  (1 s on, 4 s off) while the state is "Ringing".
- **App icon:** a white handset on green, made by `tools/make-icon.swift` (compile with `swiftc`; the
  interpreter crashed on it) into `ios/SoftPhone/Assets.xcassets`.

## 13. "The SIP client did not start" on a mobile network

The app suddenly could not register at all: the log said "phone: the SIP client did not start" and
a relaunch did not help. Running with `TPORT_DEBUG=9 NTA_DEBUG=3 NUA_DEBUG=3` in the launch
environment (`devicectl ... --environment-variables '{...}'`) showed Sofia-SIP walking every local
address for a wildcard bind and failing on the second `192.0.0.6` with "Address already in use":
on a mobile network (IPv4 over IPv6, 464XLAT) two interfaces report the same address.

Fix: the app finds the one local address that reaches the server (`Sip/LocalAddress.swift`: a UDP
socket is connected, nothing is sent, and its own address is read) and writes it into `local_url`
with the transport. The wildcard remains only as a fallback. Leaving `local_url` out does not work:
the library then binds every transport on the port and the WebSocket one collides with TCP.

Also: the client is restarted when the phone changes network (`Sip/NetworkChange.swift`), never in
the middle of a call, so its DNS servers and address are fresh.

## Next

A call with real audio between the iPhone and another phone, then the invite-code enrolment.
