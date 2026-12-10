<div align="center">

<img src="docs/banner.jpg" alt="Ecom Admin Panel" width="100%">

# Ecom Admin Panel

**A Firebase back office for a small online shop.**<br>
Regions, banners, catalogue, customers, delivery staff and orders in a Flutter web app you can try locally without a Firebase account.

[![License](https://img.shields.io/badge/license-all%20rights%20reserved-F4A261.svg)](#-licence-and-security) 
[![Emulator](https://img.shields.io/badge/try%20it-Firebase%20emulator-E76F51)](#-try-it-locally-with-the-emulator)
<br>
[![Flutter](https://img.shields.io/badge/Flutter-3.35%2B-02569B?logo=flutter&logoColor=white)](https://flutter.dev) 
[![Dart](https://img.shields.io/badge/Dart-3.8%2B-0175C2?logo=dart&logoColor=white)](https://dart.dev) 
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20·%20Firestore%20·%20Storage-FFCA28?logo=firebase&logoColor=black)](https://firebase.google.com) 
[![Platform](https://img.shields.io/badge/platform-Web-264653)](#-build-and-deploy-on-the-web)

<a href="#-try-it-locally-with-the-emulator"><img src="https://img.shields.io/badge/▶%20Try%20it%20locally-E76F51?style=for-the-badge" alt="Try it locally"></a>
<a href="#-firebase-setup"><img src="https://img.shields.io/badge/Set%20up%20Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black" alt="Set up Firebase"></a>

</div>

---

A browser-based admin panel for running a small, single-store ecommerce business on Firebase. Store staff use it to manage service regions, home-screen banners, categories, products, customers, delivery staff and orders. It is the back office for a separate Flutter customer app and delivery app that read and write the same Firebase project.

It runs on current Flutter with null safety and the latest FlutterFire packages, and you can try it locally **without a Firebase account** by using the Firebase Emulator Suite and the included sample data.

## ✨ Features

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
| Counter billing | Scan products with a USB/Bluetooth barcode scanner (works even when no field is selected). Scanning a customer's club card QR applies their category prices (Silver, Gold, Diamond, Platinum) and adds 1 point per rupee when the bill is paid, in the same save as the sale. A category picked for a card holder is saved to their card. Shows an invoice with the card and points | `Sales`, `ClubCards` |
Images are uploaded to Firebase Storage.

| | Feature | What it does |
| :-: | --- | --- |

## 📸 Screenshots

Taken from this code running against the Firebase emulator with the sample data in `tool/seed/`.

<img src="docs/screenshots/dashboard.png" width="820" alt="Dashboard">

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

## 👥 Who it's for

- Developers learning how to build a Firebase-backed admin dashboard in Flutter Web.
- Small store owners or freelancers who want a starting point for an order and catalogue back office.

## 🏗 Architecture

```mermaid
flowchart LR
    Admin["Admin panel<br/>(this repo, Flutter web)"]
    Cust["Customer app<br/>(Flutter)"]
    Del["Delivery app<br/>(Flutter)"]

    subgraph Firebase["Firebase project"]
        Auth["Authentication<br/>admins and delivery staff"]
        FS[("Cloud Firestore<br/>Regions, Banners, Category, Tags,<br/>Products, Orders, Items, Users,<br/>Employee, Admins")]
        ST[("Cloud Storage<br/>product, category, banner,<br/>staff images")]
    end

    Admin --> Auth & FS & ST
    Cust --> FS
    Del --> FS
    Emu["Firebase Emulator Suite<br/>+ tool/seed sample data"] -. local dev .-> Admin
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

## 🧰 Tech stack

- Flutter Web (Dart 3, null safe)
- `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`
- `image_picker`, `dotted_border`, `intl`
- Firebase Emulator Suite for local development

## ✅ Prerequisites

- Flutter 3.35 or newer (`flutter --version`) with web enabled, and Google Chrome.
- Node.js 20 or newer and the Firebase CLI: `npm install -g firebase-tools`.
- Java 21 or newer, only if you want to run the local emulators.
- A Google account, when you are ready to create a real Firebase project.

## 🎯 Flutter and Dart compatibility

| | Version |
| --- | --- |
| Dart SDK constraint (`pubspec.yaml`) | `^3.8.0` |
| Flutter | 3.35 or newer |

**Checked on 2026-12-10:**

- ✅ `flutter pub get`, `flutter analyze` (no errors) and `flutter build web --release` succeed with Flutter 3.50.2.

## 💻 Try it locally with the emulator

No Firebase account needed.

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

Sign in with `admin@example.com` / `admin123`. To try counter billing, open **New bill** and type `8900000000017` (rice) then `ECOM000000000001` (a Gold club card), each followed by Enter, as a scanner would. The emulator UI at http://localhost:4000 shows the data, and any password emails the app sends.

## 🔥 Firebase setup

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

## ⚙️ Environment configuration

The Firebase web config is passed at build time with `--dart-define-from-file=firebase.env.json` (see `lib/firebase_options.dart`). Copy `firebase.env.example.json` and fill it in. The file is git-ignored.

| Variable | Required | What it is |
| --- | --- | --- |
| `FIREBASE_API_KEY` | Yes | Web API key from the Firebase console |
| `FIREBASE_APP_ID` | Yes | Web app id |
| `FIREBASE_MESSAGING_SENDER_ID` | Yes | Sender id |
| `FIREBASE_PROJECT_ID` | Yes | Project id |
| `FIREBASE_AUTH_DOMAIN` | Yes | Usually `<project-id>.firebaseapp.com` |
| `FIREBASE_STORAGE_BUCKET` | Yes | Default Storage bucket |
| `FIREBASE_MEASUREMENT_ID` | No | Google Analytics id, can be empty |
| `USE_FIREBASE_EMULATOR` | No | `true` connects to the local Auth, Firestore and Storage emulators |

## 🤖 Build for Android

Not supported. This project is a Flutter **web** app and has no `android/` or `ios/` folders. The matching customer and delivery apps are the mobile apps.

## 🌐 Build and deploy on the web

```bash
flutter build web --dart-define-from-file=firebase.env.json
firebase deploy --only hosting
```

`firebase.json` serves `build/web` and rewrites every path to `index.html`.

## 🎨 Branding

The app uses neutral "Ecom Admin" branding. To make it yours:

- Change the name in `lib/main.dart` (`MaterialApp.title` and the sidebar header), `lib/screens/login.dart`, `web/index.html` and `web/manifest.json`.
- Replace `web/favicon.png` and the icons in `web/icons/` with your logo (192×192 and 512×512 PNGs, plus maskable versions).
- Change the colours in `lib/main.dart`: `_brandColor` for the sidebar and `colorSchemeSeed` for the rest.
- The currency symbol `₹` is used in the order, product and dashboard screens. Search for `₹` to change it.

## 🗺️ Roadmap

- [x] Runs on current Flutter and FlutterFire
- [x] Local emulator with sample data
- [ ] Store the customer UID on orders and tighten the order rules
- [ ] CI workflow
- [ ] More tests

## ⚠️ Known limitations

- **Order privacy.** Any signed-in user can read orders, because the original customer app does not store the customer's UID on each order. Once it does, tighten the `Orders` rule in `firestore.rules`.
- **Customer app compatibility.** Field names (`booking`, `deliveryBoy`, `tags` and so on) match the existing customer and delivery apps. Products saved by this version store `pincode` as a list and add a `search` keyword list.
- **Delivery staff accounts.** Registering a partner sends them a password set-up email from Firebase Auth. Customise that email template in the Firebase console.
- **Tests.** Only small unit tests for the data helpers (`flutter test`). There is no CI yet.
- Flutter Web only. There are no Android or iOS builds.

## 🤝 Contributing

Issues and pull requests are welcome.

1. Fork the repo and create a branch from `main`.
2. Keep changes focused, run `flutter analyze` and `flutter test`, and try your change against the emulator.
3. Never commit `firebase.env.json`, service-account JSON files, keystores or `.env` files. `.gitignore` already blocks them.
4. Open a pull request that explains what changed and how you tested it.

## 🔗 Related projects

- [Ecommerce-App-using-Flutter-and-Firebase](https://github.com/vaibhavhariramani/Ecommerce-App-using-Flutter-and-Firebase): Flutter customer app.
- [delivery-app-using-flutter](https://github.com/vaibhavhariramani/delivery-app-using-flutter): Flutter delivery app.
- [local-bazaar](https://github.com/vaibhavhariramani/local-bazaar): the newer multi-store platform (customer, admin and delivery apps).

## 📄 Licence and security

- **Licence:** this repository has no licence file yet, so all rights are reserved by the author. Contact the maintainer if you want to reuse the code.
- **Security:** please do not open public issues for vulnerabilities. Contact the maintainer privately through [LinkedIn](https://www.linkedin.com/in/vaibhav-hariramani/).

---

<div align="center">
  Made with ❤️ in 🇮🇳 by <a href="https://github.com/vaibhavhariramani">Vaibhav Hariramani</a>
</div>
