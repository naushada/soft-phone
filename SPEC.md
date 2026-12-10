# Softphone app: specification

Status: draft for review. Nothing is built.

## 1. Goal

A phone app, one for iOS (`ios/`) and one for Android (`android/`), that:

1. lets the user **register** the phone to our VPS (`in-media.duckdns.org`),
2. **shows** with an icon whether it is registered,
3. **lists** the other registered users and lets the user **call** one or **disconnect** (hang up).

The server side already exists and is not changed by this spec: Kamailio (SIP registrar and proxy, digest login) with rtpengine (audio relay). See `stun/docs/kamailio-contabo-setup.md`.

## 2. Server contract (what the app talks to)

| Purpose | Address | Notes |
|---|---|---|
| SIP | `in-media.duckdns.org`, port **5080**, UDP (TCP also open) | digest authentication, realm/domain = the account's domain |
| Audio | relayed by rtpengine, UDP **30000-40000** | the app only sends and receives RTP to the address in the SDP it is given |
| Peer list | `https://in-media.duckdns.org/peers.txt` | HTTPS, HTTP basic login; one line per registered user |
| Enrolment | `https://in-media.duckdns.org/enrol`, `/confirm` | invite-code account creation, section 3a; the server part is new work |

Peer list line format (from `server/peerlist`):

```text
sip:bob@in-media.duckdns.org:5080 bob
```

The first token is the SIP address, the rest is the display name. The list refreshes on the server about every 15 s, and a user vanishes within about 20 s of unregistering. A phone that dies without unregistering stays listed until its registration expires.

TLS for SIP (SIPS) is "phase D, later" on the server. Until then the app uses UDP, and the transport field offers TCP; TLS is shown disabled.

## 3. Getting an account

The first-run screen and the settings screen offer two ways to get an account:

- **Create account** (invite code, section 3a): the normal way.
- **Use an existing account** (manual fields, section 3b): for accounts the admin made by hand with `kamctl add`.

### 3a. Create account with an invite code

There is no open sign-up: an account can only be made with a code the server admin gave to that person.

**Admin, on the VPS:** `devices.py invite "Alice"` makes the account's user name (8 hex digits) and prints an invite code once, in the form `3fa9c01b-hjkmnpqrst`: the user name, a dash, and a secret of 10 lowercase letters (the same form as a device activation code). Only a hash of the secret is stored, with the name. `devices.py list | revoke | reopen` work on the user name, as for a Pi. The admin hands the code to the user in person or in a private message.

**Screen fields**

| Field | Rule |
|---|---|
| Invite code | the whole code, `8 hex digits - 10 letters`, checked in the app before sending; spaces ignored, case ignored |

The display name is the one the admin typed with `invite`; the app shows it in the reply and the peer list shows it. (Letting the user change it is an open question, section 12.)

The server address is fixed to `in-media.duckdns.org` on this path (an advanced link lets a tester change it).

**Flow**

```text
app: splits the invite code into serial and code
app ──HTTPS POST /enrol {serial, code}──▶ server
server: checks the code, makes random passwords,
        creates the SIP account (kamctl) and the peer-list login
app ◀── {name, sip_username, sip_password, list_user, list_password}
app: stores them, registers; once registered (200 OK):
app ──HTTPS POST /confirm {serial, sip_password}──▶ server: the code is spent
```

- The server made the user name when the admin ran `invite`. The user never types a user name or password. This is the Pi enrolment (`softphone/ENROLLMENT.md`) unchanged on the wire: the invite's first part is the serial.
- There is no install id: the code is single-use and dies at `/confirm`, so binding it to a phone adds nothing the code does not already give.
- If the reply is lost, the same serial and code may be sent again until the app confirms, for at most 24 hours from the first use; each time new passwords replace the old ones. A code never used does not expire.
- The app repeats `/confirm` until the server answers. Retries wait 5 s, doubling to 5 min.
- Errors shown: code wrong or already used (the same text for both, so codes cannot be probed), too many tries (wait and retry), no network, server error. The code is kept in memory only, never on disk or in logs.
- Requests are limited per source address; after 5 wrong codes that address waits before trying again. HTTPS only; the app verifies the certificate.

**Revoking:** `devices.py revoke` deletes the account and its registration and the peer-list login. At its next registration the app gets `401`/`403`, shows "Account removed, enter a new invite code" and clears the saved login. With no network or no answer it keeps the login and retries.

**Reinstall or new phone:** the saved login is gone, so the admin runs `devices.py reopen`, which removes the old account and prints a new activation code (give the user `SERIAL-CODE`).

The peer list login comes with the account, so on this path the peer-list fields below are filled automatically and hidden.

### 3b. Existing account: registration fields

The settings screen has one switch, **Register to server**, and the fields below. Registration starts only when the required fields are filled and the switch is on. After 3a the fields show the created account, read-only, apart from the display name.

#### Required

| Field | Default | Rule |
|---|---|---|
| Server | `in-media.duckdns.org` | host name; no scheme, no port |
| Username | none | the SIP user of the account, lower case, as made by the admin (`kamctl add`) |
| Password | none | hidden, with a show toggle; never logged |
| Display name | the username | what the other side sees in its list and on its phone |

#### Optional / advanced (collapsed by default)

| Field | Default | Rule |
|---|---|---|
| Port | `5080` | 1-65535 |
| Transport | `UDP` | `UDP`, `TCP`; `TLS` disabled until the server has it |
| Auth username | the username | only when it differs from the username |
| Registration expiry (s) | `300` | 60-3600; the app re-registers at half of it |
| Peer list URL | `https://in-media.duckdns.org/device/peers.txt` | https only. This address takes the account's own SIP user name and password, so there is no second login (the server check is `server/enrol/sip_logins.py`) |
| Peer list user / password | empty: the SIP login is used | Only for a list address with a login of its own (for example the shared `/peers.txt`); a refused login shows an error line, not an empty list |
| Register at app start | on | remembers the switch |

Validation shows beside the field, before the switch can turn on. The settings are saved when the user leaves the screen.

Storage: the password and the peer list password go to the **iOS Keychain** and the **Android Keystore** (encrypted preferences). Other fields go to normal app preferences. Nothing is written to logs, crash reports or backups (Android: exclude from auto-backup).

Hand-made accounts are made by the server admin; the app cannot make one without an invite code.

## 4. Registration state and the icon

A status icon is always visible in the top bar of the main screen and on the settings screen. Colour is never the only signal: each state also has a shape and a text label (accessibility).

| State | Icon | Label | When |
|---|---|---|---|
| Off | grey phone with a slash | Not registered | switch off or fields missing |
| Registering | amber phone with a spinner | Registering... | REGISTER sent, no final answer yet |
| Registered | **green phone with a check** | Registered to in-media.duckdns.org | `200 OK` received, binding alive |
| Failed | red phone with an exclamation mark | reason, below | any failure |

Failure reasons shown as text: wrong user or password (`401`/`403` after credentials), server not reachable (no answer, DNS failure), no network, server busy (`5xx`), other (the code). Tapping the icon opens the settings screen. The app retries a failed registration with back-off (5 s, 10 s, 20 s, up to 5 min) and at once when the network returns.

A registered binding is kept alive by re-registering at half the expiry, and by re-registering when the phone's network changes (Wi-Fi to mobile data), since the server sees a new source address.

Unregistering (switch off, or the app quits normally) sends `REGISTER` with `Expires: 0`.

## 5. Main screen: list, call, disconnect

Shown once the state is **Registered**; otherwise it shows the status text and a button to the settings.

- **Peer list:** every user from `peers.txt` except the user's own address, shown by display name with the SIP user under it. Pull to refresh; automatic refresh every 15 s while the screen is visible. Empty list shows "Nobody else is registered". A fetch error keeps the last list, greyed, with the error line.
- **Call:** a Call button per row (or select a row, then press **Call** at the bottom). It sends `INVITE` to that peer's SIP address through Kamailio.
- **Call states** shown on a call panel above the list: Calling, Ringing, Connected (with a running time), Ending. The list rows' Call buttons are disabled during a call (one call at a time in v1).
- **Disconnect:** a red Disconnect button on the call panel. In Calling and Ringing it sends `CANCEL`; when Connected it sends `BYE`. The panel closes when the final answer arrives.
- **Incoming call:** a full-screen answer panel (caller name, Answer, Decline). Answer sends `200 OK`; Decline sends `603`. When connected the Disconnect button applies as above.
- **In call controls:** mute and speaker toggle.
- **Peer busy / no answer / not found:** the panel shows the reason (`486`, `480`, `404`, `408`) and closes after the user dismisses it.

## 6. Media

- Codecs: **PCMU and PCMA** (G.711) required, offered in that order. Other codecs (Opus) only after the server's rtpengine setup is confirmed to pass them.
- The app sends a normal SDP offer with its own local address; **rtpengine rewrites it on the server**, so the app does not need STUN or ICE for the media in v1. The app takes the audio address from the SDP in the answer.
- NAT keep-alive: send RTP (or comfort noise) from the first moment of the call, so the NAT mapping is open for the relayed audio.
- DTMF: RFC 4733, not in the v1 UI.
- Audio session: iOS `AVAudioSession` category `playAndRecord`, mode `voiceChat`; Android `AudioManager` mode `MODE_IN_COMMUNICATION`. Both ask for microphone permission at the first call or the first Register.

## 7. Platform behaviour

| | iOS | Android |
|---|---|---|
| Language / UI | Swift, SwiftUI | Kotlin, Jetpack Compose |
| Minimum OS | iOS 16 | Android 8.0 (API 26) |
| SIP and audio | our C++ `sip-client -a control`, started by the app, over stdin/stdout pipes | the same client, built with the NDK |
| Background | v1: **foreground only**. Registration drops when the app is suspended | v1: a **foreground service** with a notification keeps the registration while the switch is on |
| Permissions | microphone, local network | microphone, notifications (API 33+), foreground service |

The apps are only the UI. All SIP, RTP and audio is done by the same `sip-client` the Pi's Java and web screens use (stun repo, `softphone/SPEC.md` section 4: the line protocol; `modules/sip`). The app writes the client's Lua config from the settings, starts it, sends `ACCOUNT user password` when the client asks (`NEED_ACCOUNT`), and shows `REGISTERED` / `REGISTER_FAILED <code>`. The client retries a failed REGISTER itself (5 s doubling to 5 min), so the app only reports. The password goes over the pipe only, never into the config file.

On Android the client is shipped as `libsip_client.so` and run from the app's native library folder. On iOS an app may not start a child process, so there the client must be linked into the app as a library with the same line protocol over an in-process pipe (decide when iOS starts). Its `account_file` keeps the login in a file in app-private storage; the app deletes it before every start so the Keystore stays the only permanent home of the password.

Incoming calls to a suspended iPhone need push notifications (PushKit, CallKit) and a push gateway next to Kamailio. That is **out of scope for v1** and is the biggest later task; until then iOS can call out any time and receive only while the app is open.

## 8. Folder layout

```text
soft-phone/
  README.md
  SPEC.md          this file
  ios/             Xcode project (SwiftUI)
  android/         Gradle project (Compose)
```

## 9. Out of scope for v1

- Open sign-up without an invite code (would need email or phone verification and abuse limits).
- TLS/SIPS and SRTP (waiting for server phase D).
- Push notifications for incoming calls to a suspended app.
- Video, conference, call transfer, call history, contacts outside the peer list.
- Several accounts in one app.

## 10. Acceptance checks

0. Invite code: a valid code creates an account and the icon turns green; the same code used again after that is refused with the same text as a wrong code; after `devices.py revoke` the app shows "Account removed" at its next registration.
1. Wrong password: icon turns red with "wrong user or password"; no retry storm.
2. Correct login: icon goes amber then green; `sudo kamctl ul show` on the VPS lists the user; the user appears in another phone's list within about 20 s.
3. Switch off: the user disappears from `kamctl ul show` at once.
4. Two phones on different networks (one Wi-Fi, one mobile data): A calls B, both hear audio both ways (this proves rtpengine is in the path); Disconnect on either side ends it on both.
5. Disconnect while ringing cancels the call and B stops ringing.
6. Switching Wi-Fi to mobile data while registered returns to green within one retry cycle.
7. Airplane mode: red "no network"; green again after it is turned off.
8. The password appears in no log and no backup.

## 11. Build order (one task each)

1. Server: invite codes. Done in `server/enrol`: `devices.py invite NAME`, tests. Still to do: install it on the VPS and check with `curl`.
2. Android: project, settings screen with fields and Keychain-style storage, no networking.
3. Android: register, status icon.
4. Android: create account with an invite code (3a).
3b. Android: build `sip-client` (Sofia-SIP, oRTP, Lua, miniaudio) with the NDK and ship it as `libsip_client.so`. Built for arm64-v8a with `android/native/build.sh` (in Podman, stun cloned from git at a pinned commit). Still to do: run it on an emulator and a phone; armeabi-v7a only if the phone needs it.
5. Android: peer list fetch and screen.
6. Android: call and disconnect, audio.
7. Android: incoming call, foreground service, network change.
8. The same steps 2-7 for iOS.

Android goes first only because it needs no push work for the same result; swap if an iPhone is the main test device.

## 12. Open questions

1. May the user change the display name the admin typed? It needs a small `/enrol` change (a `display_name` field, checked and unique); v1 leaves the admin's name.
2. Is Opus wanted now? It needs a check of the rtpengine build on the VPS.
3. Do the apps need to reach the Pi/Cisco phones in the same peer list? (They already appear in it.)
4. Should the client accept `ACCOUNT` without saving the login to `account_file`? Today the app deletes the file at every start.
