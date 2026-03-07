# 👨‍👩‍👧‍👦 Family Tasks App
### Gamified Family Task Management System

A mobile application built with Flutter & Firebase that helps families manage tasks, rewards, and achievements in a fun and interactive way.

Designed as a flutter final project with a modular architecture and clean structure.

---

##  Overview

Family Tasks App allows parents to assign tasks to their children, track progress, approve submissions, and manage rewards — all within a secure and gamified environment.

Children can log in using a PIN, complete tasks, upload optional photos, earn points, and unlock achievements.

---
## 🎥 Demo

[![App Demo](https://img.youtube.com/vi/HCwkkjAvqHY/maxresdefault.jpg)](https://www.youtube.com/watch?v=HCwkkjAvqHY)

##  Key Features

### 👩‍👧 Parent Features
- Secure email authentication
- Child profile management
- Task creation with point system
- Review & approve task submissions
- Reward system management
- Achievement tracking
- Dashboard overview
- Session persistence

### 👦 Child Features
- PIN-based login
- View assigned tasks
- Submit tasks (with optional photo upload)
- Track completed tasks
- Redeem rewards
- View achievements
- Animated interactive UI

---

##  Architecture & Structure

The project follows a feature-based modular architecture:

```
lib/
├── core/
│   ├── constants/          # App-wide constants (colors, sizes, shadows)
│   └── firebase/           # Firebase initialization
│
├── features/
│   ├── auth/               # Authentication logic & UI
│   ├── child/              # Child-related screens & logic
│   ├── parent/             # Parent-related screens & logic
│   ├── shared/             # Shared UI components
│   └── verify_email/       # Email verification flow
│
├── providers/              # State management (Provider)
├── services/               # Firebase & business logic layer
│
└── main.dart               # App entry point
```

###  Architecture Explanation

- **core/** → Global configuration and app constants.
- **features/** → Organized by app features instead of file types.
- **providers/** → Handles application state using Provider.
- **services/** → Contains Firebase operations and backend interaction.
- **AuthGate Logic** → Controls routing based on authentication & role.
- **Session Handling** → Managed using SharedPreferences.

---

## 🗄️ Firestore Database Structure

The application uses a hierarchical Firestore structure designed for scalability and separation of concerns.
```
families (collection)
│
├── {familyId} (document)
│ ├── createdAt
│ ├── familyEmail
│ ├── parentName
│ ├── parentUid
│
│ ├── children (subcollection)
│ │ ├── {childId}
│ │ │ ├── name
│ │ │ ├── pin
│ │ │ ├── points
│ │ │ └── createdAt
│ │ │
│ │ └── achievements (subcollection)
│ │ ├── {achievementId}
│ │ │ ├── category
│ │ │ ├── metric
│ │ │ ├── progress
│ │ │ ├── target
│ │ │ ├── unlocked
│ │ │ └── unlockedAt
│
│ ├── tasks (subcollection)
│ │ ├── {taskId}
│ │ │ ├── title
│ │ │ ├── description
│ │ │ ├── category
│ │ │ ├── points
│ │ │ ├── assignedChildId
│ │ │ └── status
│
│ ├── submissions (subcollection)
│ │ ├── {submissionId}
│ │ │ ├── childId
│ │ │ ├── taskId
│ │ │ ├── status
│ │ │ ├── submittedAt
│ │ │ └── reviewedAt
│
│ └── rewards (subcollection)
│ ├── {rewardId}
│ │ ├── title
│ │ ├── minPoints
│ │ ├── isActive
│ │ └── createdAt
```

###  Design Notes

- Each family has its own isolated document.
- All related data is scoped under the family document.
- Subcollections are used to improve query performance.
- Achievements are nested under children for faster retrieval.
- Task submissions are separated from tasks to support review workflows.
---

##  Data Flow

The application follows a layered data flow pattern to ensure separation of concerns and maintain clean architecture.

###  Task Assignment Flow (Parent → Child)

1. The Parent UI triggers a Provider method.
2. The Provider calls the appropriate Service layer.
3. The Service writes the task document to Firestore.
4. The Child dashboard listens to Firestore updates.
5. The new task appears automatically in the Child interface.

---

###  Task Submission Flow (Child → Parent)

1. The Child submits a completed task.
2. The Provider calls the Submission Service.
3. The submission document is created in Firestore.
4. The Parent dashboard listens for new submissions.
5. The Parent reviews and updates the status (approved/rejected).

---

###  Achievement Update Flow

1. When a task is approved, the Service updates achievement progress.
2. The system compares `progress` with `target`.
3. If progress ≥ target:
    - `unlocked` becomes true
    - `unlockedAt` is set
4. The updated achievement is reflected in the Child UI automatically.

---

###  Architectural Principle

The data flow follows:

UI → Provider → Service → Firestore → Stream → UI

This ensures:
- Clear separation between presentation and business logic
- Scalable architecture
- Real-time updates using Firestore streams
---

##  Technologies Used

- Flutter (Dart)
- Firebase Authentication
- Cloud Firestore
- Firebase Storage
- Provider (State Management)
- SharedPreferences (Session persistence)
- Lottie Animations
- Image Picker
- Google Fonts
- HTTP package
- Modern UI design principles

---

##  Achievement Logic

The application includes a dynamic achievement system designed to encourage consistency and task completion.

Each child has an `achievements` subcollection inside their document.

###  Achievement Fields

Each achievement document contains:

- `category` → Task category (e.g., hygiene, study, prayer)
- `metric` → Type of tracked metric (e.g., categoryApprovedTasks)
- `progress` → Current progress value
- `target` → Required value to unlock
- `unlocked` → Boolean indicating completion
- `unlockedAt` → Timestamp when unlocked
- `createdAt` / `updatedAt` → Tracking timestamps

---

###  How Achievements Update

Achievements are updated automatically when:

1. A task submission is approved by the parent.
2. The system identifies the task category.
3. The corresponding achievement's `progress` value increments.
4. The system checks:


``` dart
if(progress >= target) {
unlocked = true;
unlockedAt = currentTimestamp;
}
```

5. The updated achievement is saved to Firestore.
6. The Child UI reflects the change in real time.

---

###  Gamification Design

This logic allows:

- Category-based achievements (e.g., "Finish 7 Hygiene Tasks")
- Points-based achievements (e.g., "Reach 100 Points")
- Progressive unlocking
- Real-time UI updates

The achievement system demonstrates conditional updates, dynamic progress tracking, and business logic implementation beyond basic CRUD operations.

---

##  Major Dependencies

```yaml
firebase_core
firebase_auth
cloud_firestore
firebase_storage
provider
shared_preferences
image_picker
lottie
flutter_animate
google_fonts
```

---

##  Authentication Flow

- Single Firebase account per family
- Parent login via email and password
- Child login using PIN
- Local session handling using SharedPreferences
- AuthGate-based routing system

---

##  Media Handling

- Optional image upload for task submissions
- Firebase Storage integration
- Secure file handling
---

##  How to Run the Project

1. Clone the repository:
```bash
   git clone <your-repository-link>
```
2. Install dependencies:
```bash
   flutter pub get
```
3. Configure Firebase:
    - Add google-services.json for Android
    - Add GoogleService-Info.plist for iOS

4. Run the project:
```bash
   flutter run
```
---

##  Demo Video

Watch the application demo here:

🔗 [Watch on YouTube](https://www.youtube.com/watch?v=HCwkkjAvqHY)

The video demonstrates:
- Parent registration & login
- Child PIN authentication
- Task assignment flow
- Task submission 
- Reward redemption
- Achievement unlocking
---

## 🎓 Academic Context

Developed as the Final Project for the Flutter Course  
Arab American University

This project demonstrates practical implementation of:
- State management patterns
- Firebase backend integration
- Modular architecture design
- Real-time database systems

---

##  Developed By

- Lyana Abu Baker
- Omar Kmail
- Anas Kmail

Major: Computer Systems Engineering at Arab American University Palestine

---

## 📄 License

This project is intended for academic and portfolio purposes only.  
Unauthorized commercial use is not permitted.
