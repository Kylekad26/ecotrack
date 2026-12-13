# EcoTrack

A Flutter app that estimates your carbon footprint with a short quiz, then helps you lower it.

- Email and password sign-in (Firebase Auth)
- Carbon quiz, score, dashboard and eco avatar
- Action plan: the three changes that would lower your score most
- Daily activity log scored by Google Gemini, and a chat assistant
- Weekly habit tracker and a regional leaderboard (Cloud Firestore)
- Light and dark themes

**Platform: Android only.** There is no Firebase setup for web or iOS, and the
Firebase Auth plugin does not support Linux desktop.

## Screenshots

<table>
<tr><th>Log in</th><th>Create account</th><th>Quiz</th></tr>
<tr><td><img src="docs/images/log_in.jpg" width="260" alt="Log in"></td><td><img src="docs/images/sign_up.jpg" width="260" alt="Create account"></td><td><img src="docs/images/quiz.jpg" width="260" alt="Quiz"></td></tr>
<tr><th>Carbon score</th><th>Home</th><th>Menu</th></tr>
<tr><td><img src="docs/images/score.jpg" width="260" alt="Carbon score"></td><td><img src="docs/images/home.jpg" width="260" alt="Home"></td><td><img src="docs/images/menu.jpg" width="260" alt="Menu"></td></tr>
<tr><th>Carbon dashboard</th><th>Action plan</th><th>Eco avatar</th></tr>
<tr><td><img src="docs/images/carbon_dashboard.jpg" width="260" alt="Carbon dashboard"></td><td><img src="docs/images/action_plan.jpg" width="260" alt="Action plan"></td><td><img src="docs/images/eco_avatar.jpg" width="260" alt="Eco avatar"></td></tr>
<tr><th>Profile</th><th>Leaderboard (names hidden)</th><th>Daily eco log</th></tr>
<tr><td><img src="docs/images/profile.jpg" width="260" alt="Profile"></td><td><img src="docs/images/leaderboard.jpg" width="260" alt="Leaderboard (names hidden)"></td><td><img src="docs/images/daily_log.jpg" width="260" alt="Daily eco log"></td></tr>
<tr><th>Weekly habits</th><th>AI chat</th></tr>
<tr><td><img src="docs/images/weekly_habits.jpg" width="260" alt="Weekly habits"></td><td><img src="docs/images/chat.jpg" width="260" alt="AI chat"></td></tr>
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
6. For the leaderboard's region filter, add a composite index on collection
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
| `lib/main.dart` | All screens and logic |
| `lib/screens/action_plan_page.dart` | Action plan screen and its ranking logic |
| `lib/log_history.dart` | Weekly chart and streak calculations |
| `lib/widgets/glass_card.dart` | Shared card widget |
| `assets/images/` | Images |
| `test/widget_test.dart` | Sign-in screen and score tests |
| `test/action_plan_test.dart` | Action plan tests |
| `test/log_history_test.dart` | Chart and streak tests |

### Firestore data

| Path | Contents |
|---|---|
| `leaderboard/{uid}` | display name (the part of the email before `@`), score, avatar level, rank, region |
| `habits/{uid}/logs/{yyyy-mm-dd}` | daily activity log and AI score |
| `habits/{uid}/weekly/{yyyy-Www}` | weekly habit ticks |

Quiz answers are stored on the phone only.

The weekly chart and the streak come from the daily logs. A day without a log
keeps the previous score on the chart, and days before the first log are empty.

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
- `flutter analyze` reports deprecation notices, which do not stop the build.
- Logging out or choosing *Retake Quiz* deletes the saved quiz answers on that phone.
