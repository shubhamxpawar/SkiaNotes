# Native Notes

Native Notes is a local-first desktop notes app built with Flutter, Dart, and SQLite. It includes nested pages, block editing, autosave, Markdown clipboard support, and per-page appearance settings. The app stores its database in the operating system's application-support directory.

## Run on Linux

Install the Flutter SDK and Linux desktop build prerequisites, then run these commands from the checkout.

```sh
flutter pub get
flutter run -d linux
```

The repository includes macOS and Windows runners. The app is currently verified on Linux.

## Verify

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter test integration_test -d linux
```
