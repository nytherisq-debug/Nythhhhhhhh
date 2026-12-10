# Zeno Kitty Auto

Exact flow recreation of ZenoMyID KittyFall automation from the captured HAR.

## Flow (matches capture)

1. `GET /myid/authen/v1.0/v2/login/action/check-account?phoneNumber=...`
2. `POST /myid/authen/v1.0/login/method/otp/validate-otp` → `access_token`
3. Loop `POST https://kittyfall.com.mm/Game/SaveLevelResult`
   - body: `{token, msisdn, transId, level, score:0, gameType:"Hard", gameOver:0}`
   - delay: 30–35 s (from message.json `kitty_min_delay` / `kitty_max_delay`)
   - max reward observed every 5 levels (1000 / 900 / 800 …)

## Build APK

```bash
# requires Flutter SDK + Android SDK
cd ZenoKittyAuto
flutter pub get
flutter build apk --release
# output: build/app/outputs/flutter-apk/app-release.apk
```

Or debug:

```bash
flutter run
```

## UI

- dark glass + orbitron headers
- live ring countdown while waiting delay
- pulse status card
- live monospace log (success / fail colored)
- target level slider 1–100
- session persists token + level + points

## Notes

- score is always sent as `0` (same as capture — server assigns the reward)
- gameType fixed Hard
- new UUID transId per request
- deviceId generated once and stored
