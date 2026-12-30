# Sutro (সূত্র)

The app that connects polytechnic students, teachers and alumni in Bangladesh. Flutter, for Android and iOS. The Laravel API lives in the `campus-connect` repository.

## Run it

Needs Flutter 3.50.4 or newer, and Java 21 for Android builds (it comes with Android Studio).

```
flutter pub get
flutter run
```

Without an API address the app runs on sample data that lives inside the app. Changes last until you close it. On the login page, tap Student, Alumni or Teacher to enter. In sample mode any 6 digit code works, except 000000.

## Connect the live API

1. Put the Laravel project from the `campus-connect` repository on your server. Its own guide says how. The calls are listed in [docs/API.md](docs/API.md).
2. Give the app the address of that server:

```
flutter run --dart-define=API_BASE_URL=https://api.example.com/api/v1
```

The sample buttons disappear by themselves when an address is set.

| Setting (`--dart-define=`) | What it is |
|---|---|
| `API_BASE_URL` | Laravel API address. Empty means sample data |
| `GOOGLE_SERVER_CLIENT_ID` | Web client id from Google Cloud, for Google login |
| `SHARE_BASE_URL` | Website address used in copied links |
| `AD_UNIT_ANDROID`, `AD_UNIT_IOS` | Native ad unit ids from AdMob. Google's test ads show until you set them |

## Get an APK

The newest one from `main` is on the **Releases** page as `sutro.apk`. GitHub also builds one for every pull request (**Actions > App > newest run > sutro-apk**) and opens each on Android 10, 12 and 15. It uses the live server, https://sutro.sohagops.com. To change that, open **Settings > Secrets and variables > Actions > Variables** and add `API_BASE_URL`, `SHARE_BASE_URL`, `GOOGLE_SERVER_CLIENT_ID` and `AD_UNIT_ANDROID` (leave out what you do not have yet), then run the workflow again. Or open **Actions > App > Run workflow** and type another API address. On your own computer: `flutter build apk --release`.

## Before Google Play

1. Make a signing key and create `android/key.properties`. Git ignores this file; never commit it or the key.

```
storeFile=../sutro.jks
storePassword=...
keyAlias=sutro
keyPassword=...
ADMOB_APP_ID=ca-app-pub-...~...
```

2. Set the real ad units and the Google client id with `--dart-define`.
3. For Google login, add the app id `com.campusconnect.sutro` and the SHA-1 of the signing key in Google Cloud.
4. For iOS, change `GADApplicationIdentifier` in `ios/Runner/Info.plist`, add the Google login URL scheme there, and build on a Mac.
5. Build with `flutter build appbundle --release`.

## Where things are

| Folder | What is in it |
|---|---|
| `lib/core` | Settings, colours, languages. Bangla text is in `strings_bn.dart` |
| `lib/data` | Models, every API call (`repositories.dart`), and the sample backend |
| `lib/state` | Login session, shared posts, video upload |
| `lib/widgets` | Parts used on many screens |
| `lib/features` | The screens, by topic |
| `test` | `flutter test` opens every screen on small phones in both languages |

The font is Anek Bangla, under the SIL Open Font License (`assets/fonts/OFL.txt`).
