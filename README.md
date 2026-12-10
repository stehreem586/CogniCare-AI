# cognicare_ai

A new Flutter project.

## Run the app (one click)

Double-click **`run_dev.cmd`**. It starts the emotion service (Module 2, face /
text / voice analysis) in its own window, waits until it is ready, then runs
the app in Chrome. When the app exits, the service is stopped again.

From a terminal you can choose where the app runs:

```powershell
.un_dev.cmd                 # Chrome
.un_dev.cmd -Device android # Android emulator
.un_dev.cmd -Device phone   # real phone on the same Wi-Fi (uses this PC's Wi-Fi address)
.un_dev.cmd -ServerOnly     # only start the emotion service
.un_dev.cmd -KeepServer     # leave the service running after the app exits
```

The emotion service must be installed once first (see
[`emotion_service/README.md`](emotion_service/README.md)). Without it the app
still works, but face and voice check-ins show "not connected".

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
