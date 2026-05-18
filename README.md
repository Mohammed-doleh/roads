# 🗺️ Roads — Real-Time Checkpoint Status App

A Flutter mobile application that displays live road and checkpoint statuses in the **West Bank**, updated in real time via Firebase Firestore. Status updates are fed automatically from a [Telegram bot backend](https://github.com/Mohammed-doleh/telegram_flask_bot).

---

## 📱 Screenshots

> _Add screenshots of your app here_

---

## ✨ Features

- 🗺️ **Interactive Map** — View all checkpoints on a live map with color-coded status markers
- 🟢🟠🔴 **Live Status Updates** — Each checkpoint shows Open, Traffic Jam, or Closed status
- 🔔 **Push Notifications** — Get notified when a checkpoint status changes
- 🔍 **Search** — Search for checkpoints by name
- 📋 **Latest Updates List** — Scrollable list of checkpoints sorted by most recently updated
- 📍 **User Location** — Follow your current location on the map
- 🌙 **Dark / Light Mode** — Toggle between themes, saved across sessions
- 🌐 **Arabic / English** — Full localization support for both languages
- 👤 **Authentication** — Email/password and Google Sign-In
- 🔑 **Remember Me** — Auto-login on next app open
- 🔒 **Forgot Password** — Email-based password reset

---

## 🏗️ Project Structure

```
lib/
├── main.dart                      # App entry point, theme & locale setup
├── firebase_options.dart          # Firebase configuration (auto-generated)
├── firebase_service.dart          # Auth & Firestore helper functions
└── pages/
    ├── map_page.dart              # Main map screen with markers & status list
    ├── log_in_page.dart           # Login screen (email + Google)
    ├── sign_up_page.dart          # Registration screen
    └── forgot_password_page.dart  # Password reset screen
```

---

## 🔧 Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter (Dart) |
| Database | Firebase Firestore |
| Authentication | Firebase Auth + Google Sign-In |
| Map | flutter_map + OpenStreetMap |
| Notifications | Firebase Messaging + flutter_local_notifications |
| Localization | Flutter ARB (Arabic & English) |
| State Persistence | shared_preferences |

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK installed → [flutter.dev](https://flutter.dev/docs/get-started/install)
- A Firebase project set up → [console.firebase.google.com](https://console.firebase.google.com)
- Android Studio or VS Code

### 1. Clone the repository
```bash
git clone https://github.com/Mohammed-doleh/roads.git
cd roads
```

### 2. Install dependencies
```bash
flutter pub get
```

### 3. Configure Firebase
- Go to [Firebase Console](https://console.firebase.google.com) → your project
- Download `google-services.json` (Android) and place it in `android/app/`
- Download `GoogleService-Info.plist` (iOS) and place it in `ios/Runner/`
- The `firebase_options.dart` is already configured for this project

### 4. Run the app
```bash
flutter run
```

---

## 🔥 Firestore Database Structure

```
Gate/                          ← Collection
  └── {documentId}
        ├── nameAr: "عزون"
        ├── nameEn: "Azzun"
        ├── latitude: 32.12
        ├── longitude: 35.04
        ├── stutes: "مفتوح"    ← Status field
        └── timestamp: ...

users/                         ← Collection
  └── {uid}
        ├── name: "John"
        └── email: "john@example.com"
```

---

## 🔗 Related Projects

- **Telegram Bot Backend** → [telegram_flask_bot](https://github.com/Mohammed-doleh/telegram_flask_bot)
  The Python/Flask bot that reads Telegram messages and updates Firestore automatically.

---

## 📦 Key Dependencies

```yaml
firebase_core
firebase_auth
cloud_firestore
firebase_messaging
google_sign_in
flutter_map
latlong2
geolocator
flutter_local_notifications
shared_preferences
permission_handler
flutter_localizations
```

---

## 🔒 Security Notes

- Never commit `google-services.json` or `GoogleService-Info.plist` to public repos
- Add them to `.gitignore`
- Firebase API keys in `firebase_options.dart` are restricted by Firebase security rules and SHA certificate fingerprints

---
## 🔗 Related Projects

- **Telegram Bot Backend** → [telegram_flask_bot](https://github.com/Mohammed-doleh/telegram_flask_bot)  
  The Python/Flask bot that reads Telegram messages and updates Firestore automatically.

## 📄 License

MIT License — free to use and modify.
