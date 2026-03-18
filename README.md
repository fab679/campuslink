# CampusLink

A social media app for university students — built with Flutter and Firebase.

## Features

- Email/password registration (`.edu` addresses only) and Google Sign-In
- Real-time social feed with likes, comments, reposts, and image sharing
- User profiles with editable display name, bio, and photo
- Friends system and direct messaging with image support
- Online/last-seen presence indicators
- Push notifications via Firebase Cloud Messaging
- User search (case-insensitive)
- Block and report users
- Light/dark theme toggle

---

## Setting Up Your Own Instance

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK ^3.9.0)
- A [Firebase](https://console.firebase.google.com) project
- Android Studio or VS Code with Flutter extension

---

### 1. Clone the repo

```bash
git clone <your-repo-url>
cd myapp
```

---

### 2. Create a Firebase project

1. Go to [Firebase Console](https://console.firebase.google.com) → **Add project**
2. Enable these services:
   - **Authentication** → Sign-in methods → enable **Email/Password** and **Google**
   - **Firestore Database** → Create in production mode
   - **Firebase Storage** → Create bucket
   - **Cloud Messaging** → no extra setup needed

---

### 3. Connect Flutter to Firebase

Install the Firebase CLI and FlutterFire CLI:

```bash
npm install -g firebase-tools
dart pub global activate flutterfire_cli
firebase login
```

Then run in the project root:

```bash
flutterfire configure
```

Select your Firebase project and choose Android (and iOS/web if needed). This generates `lib/firebase_options.dart` and `android/app/google-services.json` automatically.

---

### 4. Firestore Security Rules

In Firebase Console → **Firestore Database → Rules**, replace the default rules with:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    match /users/{userId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;
    }

    match /posts/{postId} {
      allow read: if request.auth != null;
      allow create: if request.auth != null;
      allow update, delete: if request.auth != null && request.auth.uid == resource.data.authorId;
    }

    match /reports/{reportId} {
      allow create: if request.auth != null;
      allow read: if false;
    }

    match /users/{userId}/friends/{friendId} {
      allow read, write: if request.auth != null;
    }

    match /chats/{chatId} {
      allow read, write: if request.auth != null;
    }

    match /chats/{chatId}/messages/{messageId} {
      allow read, write: if request.auth != null;
    }

    match /groups/{groupId} {
      allow read, write: if request.auth != null;
    }

    match /groups/{groupId}/messages/{messageId} {
      allow read, write: if request.auth != null;
    }
  }
}
```

Click **Publish**.

---

### 5. Firestore Composite Indexes

In Firebase Console → **Firestore Database → Indexes → Composite**, add:

| Collection | Field 1 | Field 2 |
|---|---|---|
| `posts` | `authorId` Ascending | `timestamp` Descending |
| `posts` | `likes` Array contains | `timestamp` Descending |

---

### 6. Install dependencies and run

```bash
flutter pub get
flutter run
```

To build a release APK:

```bash
flutter build apk --release
```

The APK will be at `build/app/outputs/flutter-apk/app-release.apk`.

---

### 7. Branding

- Replace `assets/svg/campuslink.svg` with your own logo SVG (use hardcoded hex colors — no CSS variables or animations, as flutter_svg does not support them)
- Replace launcher icons in `android/app/src/main/res/mipmap-*/ic_launcher.png`
- Update the app name in `android/app/src/main/AndroidManifest.xml` → `android:label`

---

## Project Structure

```
lib/
├── auth/           # Login, registration, auth service
├── chat/           # Direct messages and group chat
├── core/           # Router, splash screen, notification & presence services
├── feed/           # Social feed, post creation, post card widget
├── home/           # Bottom nav shell
├── profile/        # Profile screen, edit profile, user profile, widgets
└── search/         # User and post search
```

---

## Firebase Data Schema

| Collection | Key fields |
|---|---|
| `users/{uid}` | `displayName`, `displayNameLower`, `email`, `photoURL`, `bio`, `online`, `lastSeen`, `blocked[]`, `fcmToken` |
| `posts/{postId}` | `text`, `imageUrl`, `authorId`, `author`, `timestamp`, `likes[]`, `reposts[]` |
| `users/{uid}/friends/{friendUid}` | `uid`, `displayName`, `photoURL` |
| `chats/{chatId}/messages/{msgId}` | `text`, `imageUrl`, `senderId`, `timestamp` |
| `reports/{reportId}` | `reportedUserId`, `reportedBy`, `timestamp` |
