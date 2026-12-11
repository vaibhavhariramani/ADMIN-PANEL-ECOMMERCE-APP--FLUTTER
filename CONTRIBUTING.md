# Contributing

Thanks for helping out. Bug reports, fixes and small features are all welcome.

## Reporting a bug or asking for a feature

Open an issue and pick the matching template. For bugs, include the Flutter
version (`flutter --version`), the platform (Android, iOS or web) and the
steps to reproduce.

## Making a change

1. Fork the repo and create a branch from the branch you are changing
   (`git checkout -b fix/short-description`).
2. Set up Firebase for yourself with `flutterfire configure` (see the README).
   Never commit `lib/firebase_options.dart`, `google-services.json`,
   `GoogleService-Info.plist`, keystores or any API key.
3. Keep the change focused. Match the existing code style and run:
   ```bash
   flutter analyze
   flutter test
   ```
4. Open a pull request against the same branch you started from, describe
   what changed and how you tested it, and add screenshots for UI changes.

## Security issues

Please don't open a public issue for a security problem. Email the
maintainer through the contact details on the GitHub profile instead.

## License

By contributing you agree that your contributions are licensed under the
MIT License in this repository.
