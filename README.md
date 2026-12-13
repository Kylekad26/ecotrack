# EcoTrack

A Flutter app that estimates your carbon footprint with a short quiz, then helps you lower it.

- Email and password sign-in (Firebase Auth)
- Carbon quiz, score, dashboard and eco avatar
- Action plan: the three changes that would lower your score most
- Daily eco log, read by Google Gemini, and a chat assistant that knows your country and city
- Weekly habit tracker and a leaderboard for the world or your country (Cloud Firestore)
- Three colour themes, light and dark

## How the score works

The score runs from 0 to 100, and **lower is better**.

- **Quiz score.** 0 if every answer is the greenest one, 100 if every answer is the worst one.
- **Last 7 days.** Each green action takes points off and each high-carbon action adds points.
  An action counts once a day, a day moves the score by at most 5, and the week by at most 15.
- **Where actions come from.** The eco log and the Weekly Habits page. Gemini only reports which
  actions a note mentions; the app does the arithmetic.

| Change | Actions |
|---|---|
| -2 | Walked or cycled, public transport, skipped or limited AC and heating |
| -1 | Plant-based meal, lights off, short shower, reusable bag or bottle, sorted waste, cooked instead of ordering, skipped a purchase |
| +1 | Food delivery, wasted food or single-use items, unneeded purchase |
| +2 | Meat-heavy meal, hours of AC or heating |
| +3 | Drove alone |
| +5 | Took a flight |

These weights are estimates made for this app, not a scientific measurement. The quiz questions
were also written for this app. Further reading for each topic is in
[lib/sources.dart](lib/sources.dart) and in the app under *Sources & scoring*.

**Platform: Android only.** There is no Firebase setup for web or iOS, and the
Firebase Auth plugin does not support Linux desktop.

## Screenshots

<table>
<tr><th>Carbon score</th><th>Home</th><th>Action plan</th></tr>
<tr><td><img src="docs/images/score.jpg" width="260" alt="Carbon score"></td><td><img src="docs/images/home.jpg" width="260" alt="Home"></td><td><img src="docs/images/action_plan.jpg" width="260" alt="Action plan"></td></tr>
<tr><th>Carbon dashboard</th><th>AI chat</th></tr>
<tr><td><img src="docs/images/carbon_dashboard.jpg" width="260" alt="Carbon dashboard"></td><td><img src="docs/images/chat.jpg" width="260" alt="AI chat"></td></tr>
</table>

## Download

The [latest release](https://github.com/harshkadlak/ecotrack/releases/latest) has an
Android APK. It is signed with a debug key, so it is for testing only, and it is
built without a Gemini key, so the chat assistant and daily log scoring are off.
Uninstall any copy signed by a different computer first (this erases its data on
the phone). To build it yourself, follow the quick start.

## Quick start

### 1. Install the tools

| Tool | Version used here |
|---|---|
| [Flutter](https://docs.flutter.dev/get-started/install) | 3.41.4 (Dart 3.11.1) |
| JDK | 17 |
| Android SDK | Platform 36, Build-Tools 36.0.0, platform-tools |

Run `flutter doctor --android-licenses`, then `flutter doctor`. The Flutter and
Android toolchain lines should pass. The first build downloads the NDK and other
packages, so it needs a network connection and several GB of disk space.

### 2. Get the code

```bash
git clone https://github.com/harshkadlak/ecotrack.git
```
```bash
cd ecotrack
```
```bash
flutter pub get
```

### 3. Set up Firebase (required: the build fails without it)

1. Create a project in the [Firebase console](https://console.firebase.google.com/).
2. Add an **Android app** with the package name `com.example.carbon_app`.
3. Download `google-services.json` into `android/app/`.
4. Under **Authentication**, enable **Email/Password**.
5. Create a **Cloud Firestore** database and publish the rules in [firestore.rules](firestore.rules).
6. For the leaderboard's country filter, add a composite index on collection
   `leaderboard`: `region` ascending, `carbonScore` ascending.

If you already have the team's `google-services.json`, copy it in and skip the rest.

### 4. Add a Gemini key (optional)

The chat assistant and the daily log need a key from
[Google AI Studio](https://aistudio.google.com/apikey). The rest of the app works without one.

```bash
cp env.example.json env.json
```

Paste your key into `env.json`. Git ignores this file.

### 5. Run on an Android phone

1. On the phone, enable **Developer options** (tap *Build number* seven times), then **USB debugging**.
2. Connect it with a data cable and accept the *Allow USB debugging* prompt.
3. Check that it is listed:

```bash
flutter devices
```

4. Run the app:

```bash
flutter run --dart-define-from-file=env.json
```

Without `env.json`, run `flutter run`.

## Development

```bash
flutter analyze
```
```bash
flutter test
```
```bash
flutter build apk --debug --dart-define-from-file=env.json
```

### Layout

| Path | Contents |
|---|---|
| `lib/main.dart` | Screens |
| `lib/score.dart` | The score formula and the list of actions |
| `lib/activity.dart` | Each day's actions in Firestore |
| `lib/prompts.dart` | Instructions sent to Gemini |
| `lib/sources.dart` | Further reading for each quiz topic |
| `lib/profile_location.dart` | Country and city |
| `lib/widgets/cozy.dart` | Theme and shared widgets |
| `lib/screens/action_plan_page.dart` | Action plan |
| `lib/log_history.dart` | Weekly chart and streak |
| `assets/` | Images and fonts (Fredoka and Nunito, [OFL](assets/fonts/OFL.txt)) |
| `test/` | Score, chart, action plan and sign-in tests |

### Firestore data

| Path | Contents |
|---|---|
| `leaderboard/{uid}` | display name (the part of the email before `@`), score, avatar level, rank, region |
| `habits/{uid}/logs/{yyyy-mm-dd}` | that day's note and actions |
| `habits/{uid}/weekly/week-{monday}` | weekly habit ticks |

Quiz answers, country and city are stored on the phone. The country is also saved with your
leaderboard entry, and the location is sent to Gemini when you chat.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `File google-services.json is missing` | Do step 3. |
| Phone not listed | Use a data cable, not a charge-only one; enable USB debugging. |
| `no permissions` in `adb devices` (Linux) | Install the `android-sdk-platform-tools-common` package and reconnect. |
| Sign-up fails | Enable Email/Password in Firebase Authentication. |
| AI assistant says it is not set up | Add `env.json` and run with `--dart-define-from-file=env.json`. |

## Known limitations

- A key passed with `--dart-define` is still inside the built APK. Before
  releasing the app, move Gemini calls to a server.
- Release builds are signed with the debug key.
- Logging out or choosing *Retake Quiz* deletes the saved quiz answers on that phone.
