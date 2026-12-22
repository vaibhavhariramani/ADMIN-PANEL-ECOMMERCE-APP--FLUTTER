<div align="center">

<img src="docs/icon.png" width="120" alt="Ecom Admin icon">

# Ecom Admin: store back office

**An open-source Flutter + Firebase admin and staff app for a single grocery or general store.**<br>
Counter billing with a barcode scanner, catalogue and stock, online orders, loyalty, customers, staff attendance and salary, in one web and Android app.

[![CI](https://github.com/vaibhavhariramani/ADMIN-PANEL-ECOMMERCE-APP--FLUTTER/actions/workflows/ci.yml/badge.svg)](https://github.com/vaibhavhariramani/ADMIN-PANEL-ECOMMERCE-APP--FLUTTER/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-0F9D6C)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-stable-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%C2%B7%20Firestore%20%C2%B7%20Functions-FFCA28?logo=firebase&logoColor=black)](https://firebase.google.com)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-34D399)](CONTRIBUTING.md)

<a href="https://ecom-admin-demo-vh.web.app"><img src="https://img.shields.io/badge/Open%20the%20web%20demo-0F9D6C?style=for-the-badge&logo=googlechrome&logoColor=white" alt="Open the web demo"></a>
<a href="https://github.com/vaibhavhariramani/Ecommerce-App-with-Admin-Panelusing-Flutter-and-Firebase"><img src="https://img.shields.io/badge/Customer%20app%20repo-064E3B?style=for-the-badge&logo=github" alt="Customer app repo"></a>

</div>

## Screenshots

From the live demo at [ecom-admin-demo-vh.web.app](https://ecom-admin-demo-vh.web.app) (demo Firebase project, no real store data).

| Desktop | Phone |
|---|---|
| <img src="docs/screenshots/login-desktop.png" width="520" alt="Staff sign-in, desktop"> | <img src="docs/screenshots/login-mobile.png" width="200" alt="Staff sign-in, phone"> |

## Features

Who can do what:

| | Super admin | Employee |
|---|---|---|
| Make a bill | Checks out directly | Sends it for approval |
| Approve bills and attendance | Yes | No |
| Clock in and out | n/a | Yes |
| Products, stock, categories, offers, banners | Yes (can delete) | Add and edit |
| Online orders, customers, notifications | Yes | No |
| Add and remove staff | Yes | No |

| | Feature | What it does |
| :-: | --- | --- |
| 🧾 | **Counter billing** | Scan barcodes with the camera, build the bill, print a PDF invoice or send it on WhatsApp. Employees send bills for approval; the owner checks out directly. |
| 📦 | **Catalogue and stock** | Products, stock (kept separate from pack size), categories, home-screen banners and offers that remember the previous price. |
| 🛒 | **Online orders** | Orders from the store's shopping app, with details and status changes. |
| ⭐ | **Loyalty** | Award and redeem loyalty points on bills. |
| 👥 | **Customers** | Customer list and full purchase history. |
| 🔔 | **Push notifications** | Send offers to app users through OneSignal, from a Cloud Function. |
| 🗓️ | **Staff** | Roster, clock in and out, attendance approval, leave and salary. |
| 📒 | **Day book and sales** | Daily cash book and sales reports. |
| 🔐 | **Roles from custom claims** | Super admin, manager and employee, enforced by Firebase custom claims. |
| 🌗 | **Light and dark mode** | Two complete themes. |

## Run it

```bash
git clone https://github.com/vaibhavhariramani/ADMIN-PANEL-ECOMMERCE-APP--FLUTTER.git
cd ADMIN-PANEL-ECOMMERCE-APP--FLUTTER
flutter pub get
```

The repo ships no Firebase keys. Connect your own project:

1. Create a project in the [Firebase console](https://console.firebase.google.com). Turn on **Authentication** (Email/Password and Google), **Cloud Firestore** and **Storage**. Cloud Functions need the Blaze plan.
2. Generate the config (all output files are git-ignored):
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --project=<your-project-id>
   ```
3. Put your project id in `.firebaserc`, your Hosting site in `firebase.json`, and your project id in `web/b.html` (short bill links).
4. Deploy the backend: `firebase deploy --only firestore,functions`. For push notifications, set `ONESIGNAL_APP_ID` in `functions/.env` and the secret with `firebase functions:secrets:set ONESIGNAL_REST_API_KEY`.
5. Run: `flutter run -d chrome`.

The first account to sign in needs the `superadmin` custom claim; set it once with the Firebase Admin SDK or from the Firebase console's Cloud Shell.

Without step 2 the app still compiles if you copy `lib/firebase_options.example.dart` to `lib/firebase_options.dart`, but it can't reach a backend.

## CI

`.github/workflows/ci.yml` runs `flutter analyze`, `flutter test` and a web build on every push and pull request. On `main` it also deploys to Firebase Hosting once you add these repository secrets:

| Secret | Used for |
|---|---|
| `FIREBASE_OPTIONS_DART` | Contents of your `lib/firebase_options.dart` (otherwise the placeholder is used) |
| `FIREBASE_SERVICE_ACCOUNT` | Deploying to Firebase Hosting |

## Dev environment (shared sandbox)

`.github/workflows/deploy-dev.yml` deploys the panel to a **dev/sandbox Firebase project**, the same one the [Ecom store app](https://github.com/vaibhavhariramani/Ecommerce-App-using-Flutter-and-Firebase) deploys to, so both apps share one test database. Keep it separate from any live store project. Its config and key exist only as Actions secrets, so forks and clones never see or use them, and the workflow skips until they are set.

| Secret (repo or `dev` environment) | Used for |
|---|---|
| `DEV_FIREBASE_SERVICE_ACCOUNT` | Service-account JSON with the **Firebase Admin** role on the dev project |
| `DEV_FIREBASE_WEB_CONFIG` | The dev project's web app `firebaseConfig` |
| `DEV_ADMIN_EMAIL` (optional) | Your sign-in email: after you sign in once, the next run gives it the admin role |

The panel goes to `https://<project>-admin.web.app` (set the `DEV_ADMIN_SITE` variable to choose another site id). For Google sign-in there, add that domain under Authentication > Settings > Authorized domains. Email/password sign-in works without it.

## Related projects

- [Ecommerce-App-with-Admin-Panelusing-Flutter-and-Firebase](https://github.com/vaibhavhariramani/Ecommerce-App-with-Admin-Panelusing-Flutter-and-Firebase): the customer shopping app that orders from this store.
- [delivery-app-using-flutter](https://github.com/vaibhavhariramani/delivery-app-using-flutter) (`single-store` branch): the delivery app.
- [multi-store-ecommerce-admin](https://github.com/vaibhavhariramani/multi-store-ecommerce-admin): the multi-store version of this panel.

## Contributing

Issues and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first, and never commit Firebase config, keystores or `.env` files.

## License

[MIT](LICENSE) © Vaibhav Hariramani
