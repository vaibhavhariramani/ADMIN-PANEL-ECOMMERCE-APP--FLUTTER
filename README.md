# Ecom Admin Panel (Flutter Web + Firebase)

A browser-based admin panel for running a small, single-store ecommerce business on Firebase. Store staff use it to manage service regions, home-screen banners, categories, products, customers, delivery staff and orders. It is the back office for a separate Flutter customer app and delivery app that read and write the same Firebase project.

It runs on current Flutter (3.35 or newer) with null safety and the latest FlutterFire packages, and you can try it locally without a Firebase account by using the Firebase Emulator Suite and the included sample data.

![Dashboard](docs/screenshots/dashboard.png)

## Who this is for

- Developers learning how to build a Firebase-backed admin dashboard in Flutter Web.
- Small store owners or freelancers who want a starting point for an order and catalogue back office.

## Features

| Section | What it does | Firestore collection |
| --- | --- | --- |
| Sign-in | Email and password sign-in. Only users listed in `Admins` get in | `Admins` |
| Dashboard | Counts of new, in-progress and completed orders, revenue, products, customers, staff and regions | all |
| Regions | Add, search and delete the service areas (city, area, pincode, delivery charge) | `Regions` |
| Banners | Upload and delete the home-screen slider images shown in the customer app | `Banners` |
| Customers | List registered customers, search by name or phone, filter by region | `Users` |
| Categories | Add and delete categories (cover image, icon, sort order) and their sub-categories | `Category`, `Tags` |
| New product | Five-step wizard: details and image, categories, prices, pincodes, review | `Products` |
| All products | Search, filter by category, edit or delete products | `Products` |
| Orders | In progress, completed and cancelled lists with search and pincode filter. Open an order to see items, the price breakdown, customer and address, change its status or assign a delivery partner | `Orders`, `Items` |
| Delivery partners | Register delivery staff (creates their sign-in account and emails them a link to set a password) and list them | `Employee` |

Images are uploaded to Firebase Storage.

## Screenshots

These were taken from this code running against the Firebase emulator with the sample data in `tool/seed/`.

| | |
| --- | --- |
| ![Orders in progress](docs/screenshots/orders.png) | ![Order details](docs/screenshots/order-details.png) |
| Orders in progress | Order details |
| ![Products](docs/screenshots/products.png) | ![New product wizard](docs/screenshots/new-product.png) |
| Products | New product wizard |
| ![Categories](docs/screenshots/categories.png) | ![Banners](docs/screenshots/banners.png) |
| Categories and sub-categories | Home slide banners |
| ![Regions](docs/screenshots/regions.png) | ![Customers](docs/screenshots/customers.png) |
| Service regions | Customers |
| ![Delivery partners](docs/screenshots/delivery-partners.png) | ![New delivery partner](docs/screenshots/new-delivery-partner.png) |
| Delivery partners | Register a delivery partner |
| ![Sign in](docs/screenshots/login.png) | |
| Sign in | |

## Architecture

```
Flutter Web admin (this repo) ─┐
Flutter customer app ──────────┼──► Firebase project
Flutter delivery app ──────────┘     ├─ Authentication (admins and delivery staff)
                                     ├─ Cloud Firestore (catalogue, orders, users, staff)
                                     └─ Cloud Storage (product, category, banner, staff images)
```

```
lib/
  main.dart               Firebase start-up, sign-in gate, sidebar shell
  firebase_options.dart   Reads your Firebase web config from --dart-define values
  data/                   Collection names, Firestore queries and field helpers
  services/               Image picking and upload to Storage
  widgets/                Shared UI pieces (tables, image boxes, dialogs)
  screens/                One file per section
tool/seed/                Sample data and images for the local emulator
firestore.rules           Firestore security rules
storage.rules             Storage security rules
```

Screens talk to Firestore through `lib/data/data_provider.dart` and use live snapshots, so changes from the customer or delivery apps show up straight away.

## Tech stack

- Flutter Web (Dart 3, null safe)
- `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`
- `image_picker`, `dotted_border`, `intl`
- Firebase Emulator Suite for local development

## Prerequisites

- Flutter 3.35 or newer (`flutter --version`) with web enabled, and Google Chrome.
- Node.js 20 or newer and the Firebase CLI: `npm install -g firebase-tools`.
- Java 21 or newer, only if you want to run the local emulators.
- A Google account, when you are ready to create a real Firebase project.

## Try it locally with the emulator (no Firebase account needed)

```bash
git clone https://github.com/vaibhavhariramani/ADMIN-PANEL-ECOMMERCE-APP--FLUTTER.git
cd ADMIN-PANEL-ECOMMERCE-APP--FLUTTER
flutter pub get

# Terminal 1: start Auth, Firestore and Storage emulators
firebase emulators:start --project demo-ecom

# Terminal 2: load sample regions, products, orders, customers and staff
node tool/seed/seed_emulator.mjs

# Terminal 2: run the app against the emulators
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true
```

Sign in with `admin@example.com` / `admin123`. The emulator UI at http://localhost:4000 shows the data, and any password emails the app sends.

## Set up your own Firebase project

No Firebase keys are stored in this repository. You supply your own at build time.

1. **Create the project.** Go to the [Firebase console](https://console.firebase.google.com), click **Add project** and follow the steps.
2. **Register a web app.** In **Project settings → General → Your apps**, click the web icon (`</>`), name it (for example `ecom-admin`) and keep the `firebaseConfig` values it shows.
3. **Add your config.** Copy `firebase.env.example.json` to `firebase.env.json` and fill in the values from step 2. `firebase.env.json` is in `.gitignore`, so it stays on your machine.
4. **Enable Authentication.** In **Build → Authentication → Sign-in method**, enable **Email/Password**.
5. **Create Firestore.** In **Build → Firestore Database**, click **Create database** and pick a location near your users.
6. **Enable Storage.** In **Build → Storage**, click **Get started**. Images go to the project's default bucket, so there is nothing to change in the code.
7. **Link the Firebase CLI.** Run `firebase login`, then `firebase use --add` and pick your project.
8. **Deploy the security rules.** Run `firebase deploy --only firestore:rules,storage`. Read `firestore.rules` first: it lets anyone browse the catalogue, lets only admins change it, and lets signed-in users place orders.
9. **Create your first admin.** In **Authentication → Users**, click **Add user** and give yourself an email and password. Copy the new user's UID, then in **Firestore** create a collection called `Admins` with a document whose ID is that UID (any field, for example `email`). Repeat for each admin.

Then run it:

```bash
flutter run -d chrome --dart-define-from-file=firebase.env.json
```

## Build and deploy to Firebase Hosting

```bash
flutter build web --dart-define-from-file=firebase.env.json
firebase deploy --only hosting
```

`firebase.json` serves `build/web` and rewrites every path to `index.html`.

## Branding

The app uses neutral "Ecom Admin" branding. To make it yours:

- Change the name in `lib/main.dart` (`MaterialApp.title` and the sidebar header), `lib/screens/login.dart`, `web/index.html` and `web/manifest.json`.
- Replace `web/favicon.png` and the icons in `web/icons/` with your logo (192×192 and 512×512 PNGs, plus maskable versions).
- Change the colours in `lib/main.dart`: `_brandColor` for the sidebar and `colorSchemeSeed` for the rest.
- The currency symbol `₹` is used in the order, product and dashboard screens. Search for `₹` to change it.

## Known limitations

- **Order privacy.** Any signed-in user can read orders, because the original customer app does not store the customer's UID on each order. Once it does, tighten the `Orders` rule in `firestore.rules`.
- **Customer app compatibility.** Field names (`booking`, `deliveryBoy`, `tags` and so on) match the existing customer and delivery apps. Products saved by this version store `pincode` as a list and add a `search` keyword list.
- **Delivery staff accounts.** Registering a partner sends them a password set-up email from Firebase Auth. Customise that email template in the Firebase console.
- **Tests.** Only small unit tests for the data helpers (`flutter test`). There is no CI yet.
- Flutter Web only. There are no Android or iOS builds.

## Contributing

Issues and pull requests are welcome.

1. Fork the repo and create a branch from `main`.
2. Keep changes focused, run `flutter analyze` and `flutter test`, and try your change against the emulator.
3. Never commit `firebase.env.json`, service-account JSON files, keystores or `.env` files. `.gitignore` already blocks them.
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
