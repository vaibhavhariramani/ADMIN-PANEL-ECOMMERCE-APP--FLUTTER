# Ecom Admin Panel (Flutter Web + Firebase)

A browser-based admin panel for running a small, single-store ecommerce business on Firebase. Store staff use it to manage service regions, home-screen banners, categories, products, customers, delivery staff and orders. It is the back office for a separate Flutter customer app and delivery app that read and write the same Firebase project.

> **Status: legacy codebase.** This is the original 2021 version of the admin panel. It targets Flutter Web only, uses pre-null-safety Dart (`// @dart=2.9`) and old Firebase packages, and will not build on a current Flutter SDK without upgrading. Read [Known limitations](#known-limitations) before you deploy it anywhere real.

## Who this is for

- Developers learning how to build a Firebase-backed admin dashboard in Flutter Web.
- Small store owners or freelancers who want a starting point for an order and catalogue back office.

## Features

All features live in the left-hand navigation of a single-page web app.

| Section | What it does | Firestore collection |
| --- | --- | --- |
| Regions | Add and search the service regions (areas/pincodes) the store delivers to | `Regions` |
| Banners | Upload "Home Slide" banner images shown in the customer app | `Banners` |
| New Product | Multi-step form to add a product: details, category, M.R.P and price, pincodes, images | `Products` |
| Users | List registered customers with name, phone, pincode and region | `Users` |
| Category | Create categories and sub-categories with an icon, image and sort index, and manage tags | `Category`, `Tags` |
| New Employee | Register a delivery person (Firebase Auth account plus profile, licence and vehicle number) | `Employee` |
| Employee List | View registered delivery staff | `Employee` |
| Products | Search, view and update existing products | `Products` |
| Orders | Search open orders, open an order, see the shipping address and items, and move it through `Order Placed`, `Order Accepted`, `Order PickedUp`, `Order Completed` | `Orders` |
| Complete Orders | History of completed orders | `Orders` |

Images are uploaded to Firebase Storage.

## Screenshots

Screenshots have not been captured for this legacy build yet. To add them, run the app against your own Firebase project with sample data, save PNGs in `docs/screenshots/` (for example `orders.png`, `products.png`, `category.png`) and reference them here:

```markdown
![Orders](docs/screenshots/orders.png)
```

## Architecture

```
Flutter Web admin (this repo) ─┐
Flutter customer app ──────────┼──► Firebase project
Flutter delivery app ──────────┘     ├─ Authentication (employee accounts)
                                     ├─ Cloud Firestore (catalogue, orders, users, staff)
                                     └─ Cloud Storage (product, category, banner, staff images)
```

- `lib/main.dart` builds the shell: a sidebar plus a `TabBarView` with one tab per section.
- Each section is one file in `lib/` (`regions.dart`, `banners.dart`, `registor_shop.dart` for the new-product form, `category.dart`, `orders.dart`, `order_details.dart` and so on).
- `lib/componds/` holds small reusable widgets and `lib/models/data_provider.dart` holds the row models for the data tables.
- There is no separate state-management or repository layer: screens call Firestore and Storage directly.
- `functions/` is an empty Cloud Functions scaffold (Node.js). Nothing is deployed from it yet.

## Tech stack

- Flutter (Web), Dart 2.12 SDK constraint with files opted out of null safety
- `cloud_firestore`, `firebase_auth`, `firebase_storage`, `firebase` (web JS interop) packages
- Firebase JS SDK 7.x loaded in `web/index.html`
- UI helpers: `dotted_border`, `image_picker` and `image_picker_for_web`, `multi_select_flutter`, `timelines`, `intl`

## Prerequisites

- A Flutter SDK that still supports Dart 2 and non-null-safe code (Flutter 2.x, for example 2.10.5). Install it with [fvm](https://fvm.app) so it does not replace your main SDK: `fvm install 2.10.5 && fvm use 2.10.5`.
- Google Chrome, for running the web build locally.
- Node.js 14 or newer and the Firebase CLI (`npm install -g firebase-tools`), for deploying rules and hosting.
- A Google account to create a Firebase project.

## Set up your own Firebase project

Never reuse a Firebase project or credentials from this repository's history. Create your own.

1. **Create the project.** Go to the [Firebase console](https://console.firebase.google.com), click **Add project** and follow the steps.
2. **Register a web app.** In **Project settings → General → Your apps**, click the web icon (`</>`), give it a name (for example `ecom-admin`) and copy the `firebaseConfig` object it shows.
3. **Paste the config.** Open `web/index.html` and replace the `*******` placeholders in `firebaseConfig` with your values (`apiKey`, `authDomain`, `projectId`, `storageBucket`, `messagingSenderId`, `appId`, `measurementId`). Keep your filled-in copy out of public commits.
4. **Enable Authentication.** In **Build → Authentication → Sign-in method**, enable **Email/Password**. The New Employee screen uses it to create delivery-staff accounts.
5. **Create Firestore.** In **Build → Firestore Database**, click **Create database** and pick a location close to your users. The app creates the collections listed in [Features](#features) the first time it writes to them.
6. **Enable Storage.** In **Build → Storage**, click **Get started**.
7. **Point the code at your Storage bucket.** Several screens upload to hard-coded buckets from the original project. Replace each `gs://….appspot.com` URL with your own bucket (shown on the Storage page, for example `gs://your-project-id.appspot.com`):
   - `lib/banners.dart`
   - `lib/category.dart` (three places)
   - `lib/registor_shop.dart`
   - `lib/registor_employee.dart`

   Find them all with `grep -rn "appspot.com" lib`.
8. **Link the Firebase CLI.** Run `firebase login`, then `firebase use --add` and pick your project. This rewrites `.firebaserc` to point at your project.
9. **Write proper security rules before going live.** The `firestore.rules` file in this repo allows anyone to read and write everything. Replace it with rules that only let signed-in admins write (see [Known limitations](#known-limitations)), then deploy with `firebase deploy --only firestore:rules,storage`.

## Run locally

```bash
git clone https://github.com/vaibhavhariramani/ADMIN-PANEL-ECOMMERCE-APP--FLUTTER.git
cd ADMIN-PANEL-ECOMMERCE-APP--FLUTTER
flutter pub get
flutter run -d chrome
```

## Build and deploy to Firebase Hosting

```bash
flutter build web
firebase deploy --only hosting
```

`firebase.json` serves `build/web` and rewrites every path to `index.html`, so deep links work.

## Branding

The app uses neutral "Ecom Admin" branding. To make it yours:

- Change the window title in `lib/main.dart` (`MaterialApp.title`) and in `web/index.html` (`<title>`) and `web/manifest.json` (`name`, `short_name`).
- Replace `web/favicon.png` and the icons in `web/icons/` with your logo (192×192 and 512×512 PNGs, plus maskable versions).
- Adjust colours in `lib/main.dart`: the sidebar uses `Color(0xff172B4D)` and the page background `Color(0xffebebeb)`.
- The currency symbol `₹` is hard-coded in `lib/orders.dart`, `lib/completeorders.dart` and the order and product screens. Search for `₹` to change it.

## Known limitations

- **Open database.** `firestore.rules` allows unauthenticated read and write on every document. Lock it down before real use.
- **No admin login.** The panel has no sign-in screen, so anyone with the URL can use it. Add Firebase Auth sign-in and check an admin claim or allow-list in your rules.
- **Employee passwords.** New Employee creates the Firebase Auth account with the phone number as the password. Change this to a generated password or an email invite.
- **Legacy Flutter and Firebase.** Pre-null-safety Dart, `FlatButton` and the deprecated `firebase` web package mean it needs a migration to build on current Flutter.
- **Hard-coded Storage buckets** (see setup step 7).
- **No tests** beyond the default widget test, and no CI.
- Flutter Web only. The `android/` and `ios/` folders are the default scaffolds and are not configured.

## Contributing

Issues and pull requests are welcome.

1. Fork the repo and create a branch from `main`.
2. Keep changes focused, run `flutter analyze` and test against your own Firebase project.
3. Never commit Firebase configs, service-account JSON files, keystores or `.env` files. `.gitignore` already blocks the common ones.
4. Open a pull request that explains what changed and how you tested it.

## Related projects

- [Ecommerce-App-using-Flutter-and-Firebase](https://github.com/vaibhavhariramani/Ecommerce-App-using-Flutter-and-Firebase): Flutter customer app.
- [delivery-app-using-flutter](https://github.com/vaibhavhariramani/delivery-app-using-flutter): Flutter delivery app.
- [local-bazaar](https://github.com/vaibhavhariramani/local-bazaar): the newer multi-store platform (customer, admin and delivery apps).

## Security

If you find a security issue, please do not open a public issue. Contact the maintainer through [LinkedIn](https://www.linkedin.com/in/vaibhav-hariramani/) instead.

## License

This repository does not have a license file yet, so all rights are reserved by the author by default. Contact the maintainer if you want to reuse the code.

## Maintainer

[Vaibhav Hariramani](https://www.linkedin.com/in/vaibhav-hariramani/)
