const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

admin.initializeApp();

// Not a secret - OneSignal app ids are meant to be embedded client-side and
// only identify which app's notifications this is (same id already lived
// in the old client-side code this replaces). The REST API key below is
// the actual secret - it authorizes *sending* notifications, so unlike the
// app id it must never reach the client bundle.
const ONESIGNAL_APP_ID = process.env.ONESIGNAL_APP_ID || ""; // set in functions/.env
const ONESIGNAL_REST_API_KEY = defineSecret("ONESIGNAL_REST_API_KEY");

// The employment type is only recorded; access comes from the claims below.
const STAFF_ROLES = ["superadmin", "manager", "full_time", "part_time", "seasonal"];
const VALID_ROLES = [...STAFF_ROLES, "none"];

function requireSuperAdmin(request) {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Login required.");
  }
  if (request.auth.token.admin !== true) {
    throw new HttpsError("permission-denied", "Only super admins can do this.");
  }
}

/**
 * Sets the `admin`/`staff` custom claim that the app and the security rules
 * read, and mirrors it into `Staff/{uid}` so there is a roster to list.
 */
async function applyRole(userRecord, role, by) {
  const claims =
    role === "superadmin"
      ? { admin: true }
      : role === "manager"
        ? { staff: true, manager: true }
        : role === "none"
          ? {}
          : { staff: true };
  await admin.auth().setCustomUserClaims(userRecord.uid, claims);

  const staffDoc = admin.firestore().collection("Staff").doc(userRecord.uid);
  if (role === "none") {
    await staffDoc.delete();
    await admin.auth().revokeRefreshTokens(userRecord.uid);
  } else {
    await admin.auth().revokeRefreshTokens(userRecord.uid);
    await staffDoc.set({
      email: userRecord.email,
      displayName: userRecord.displayName || null,
      role,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedBy: by,
    });
  }
  logger.info("Staff role updated", { uid: userRecord.uid, role, by });
}

async function findUser(email) {
  try {
    return await admin.auth().getUserByEmail(email);
  } catch (e) {
    if (e.code === "auth/user-not-found") return null;
    throw e;
  }
}

/** Changes or removes an existing staff member's role. Super-admin only. */
exports.setStaffRole = onCall(async (request) => {
  requireSuperAdmin(request);
  const { email, role } = request.data || {};
  if (!email || typeof email !== "string") {
    throw new HttpsError("invalid-argument", "email is required.");
  }
  if (!VALID_ROLES.includes(role)) {
    throw new HttpsError(
      "invalid-argument",
      `role must be one of: ${VALID_ROLES.join(", ")}.`
    );
  }
  const userRecord = await findUser(email);
  if (!userRecord) {
    throw new HttpsError("not-found", `No account found for ${email}.`);
  }
  if (userRecord.uid === request.auth.uid) {
    throw new HttpsError("failed-precondition", "You can't change your own role.");
  }
  await applyRole(userRecord, role, request.auth.uid);
  return { uid: userRecord.uid, role };
});

/**
 * Adds a staff member, creating their sign-in if they don't have one. An
 * existing account (for example a shop customer) keeps its password.
 * Super-admin only.
 */
exports.createStaffMember = onCall(async (request) => {
  requireSuperAdmin(request);
  const { name, email, password, role } = request.data || {};
  if (typeof name !== "string" || !name.trim() || typeof email !== "string") {
    throw new HttpsError("invalid-argument", "name and email are required.");
  }
  if (!STAFF_ROLES.includes(role)) {
    throw new HttpsError("invalid-argument", "Choose a role.");
  }

  let userRecord = await findUser(email);
  const existed = userRecord !== null;
  if (!existed) {
    if (typeof password !== "string" || password.length < 8) {
      throw new HttpsError(
        "invalid-argument",
        "Password must be at least 8 characters."
      );
    }
    try {
      userRecord = await admin.auth().createUser({
        email,
        password,
        displayName: name.trim(),
      });
    } catch (e) {
      throw new HttpsError("invalid-argument", e.message);
    }
  }
  if (userRecord.uid === request.auth.uid) {
    throw new HttpsError("failed-precondition", "You can't change your own role.");
  }
  await applyRole(userRecord, role, request.auth.uid);
  return { uid: userRecord.uid, existed };
});

/**
 * Self-service account deletion (Apple App Store Guideline 5.1.1(v): any
 * app that lets someone sign in to an identity in this app must let that
 * same person delete it from within the app). Unlike setStaffRole, this
 * needs no admin/role check - a caller may only delete *their own*
 * account, identified by request.auth.uid, never someone else's.
 *
 * Deletes the Staff/{uid} profile doc (the thing that actually identifies
 * them as a person in this app, mirroring what setStaffRole writes) and
 * the underlying Firebase Auth user, so the deleted identity can never
 * sign back in. Does *not* touch Attendance or billing history tied to
 * that uid - those are retained business/payroll records a company has
 * its own reasons (and often legal obligations) to keep after someone
 * leaves, the same way they would after an employee resignation outside
 * this app; Apple's requirement is about deleting the account and the
 * data that directly identifies the person, not every historical
 * transactional record referencing it.
 */
exports.deleteAccount = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Login required.");
  }
  const uid = request.auth.uid;

  if (request.auth.token.admin === true) {
    const admins = await admin
      .firestore()
      .collection("Staff")
      .where("role", "==", "superadmin")
      .get();
    if (!admins.docs.some((d) => d.id !== uid)) {
      throw new HttpsError(
        "failed-precondition",
        "Add another super admin before deleting this account."
      );
    }
  }

  for (const name of ["Staff", "Profiles", "Identity", "JoinRequests", "Salaries"]) {
    await admin.firestore().collection(name).doc(uid).delete();
  }
  const bucket = admin.storage().bucket();
  await bucket.deleteFiles({ prefix: `ids/${uid}/` });
  await bucket.deleteFiles({ prefix: `staffphotos/${uid}` });
  await admin.auth().deleteUser(uid);

  logger.info("Account deleted", { uid });
  return { deleted: true };
});

/**
 * Sends a push notification via OneSignal, and separately records it in
 * Firestore for the customer-facing app's in-app bell/popup to read (see
 * CUSTOMER_NOTIFICATIONS.md for that contract - this repo doesn't own that
 * app's UI, only this data). Super-admin only. Runs server-side (unlike
 * the old client code this replaces) because the OneSignal REST API key
 * has to stay off the client - anyone who can read the Flutter web
 * bundle's source can read a client-embedded secret.
 *
 * request.data:
 *   title: string (required)
 *   message: string (required)
 *   audienceUids: string[] (optional) - customer Firebase uids to push to
 *     and to record for their in-app bell; omitted or empty means everyone.
 */
exports.sendPushNotification = onCall(
  { secrets: [ONESIGNAL_REST_API_KEY] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Login required.");
    }
    if (request.auth.token.admin !== true) {
      throw new HttpsError(
        "permission-denied",
        "Only super admins can send notifications."
      );
    }

    const { title, message, audienceUids } = request.data || {};
    if (!title || !message) {
      throw new HttpsError(
        "invalid-argument",
        "title and message are required."
      );
    }

    const payload = {
      app_id: ONESIGNAL_APP_ID,
      headings: { en: title },
      contents: { en: message },
    };
    // The shop app links each device with OneSignal.login(uid).
    if (Array.isArray(audienceUids) && audienceUids.length > 0) {
      payload.include_aliases = { external_id: audienceUids };
      payload.target_channel = "push";
    } else {
      payload.included_segments = ["All"];
    }

    const res = await fetch("https://onesignal.com/api/v1/notifications", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        // OneSignal's newer os_v2_app_... restricted API keys use the
        // "Key" auth scheme (legacy unprefixed REST keys used "Basic").
        Authorization: `Key ${ONESIGNAL_REST_API_KEY.value()}`,
      },
      body: JSON.stringify(payload),
    });
    const resJson = await res.json();
    if (!res.ok || (resJson.errors && resJson.errors.length > 0)) {
      logger.error("OneSignal send failed", resJson);
      throw new HttpsError(
        "internal",
        Array.isArray(resJson.errors)
          ? resJson.errors.join(", ")
          : "Failed to send notification."
      );
    }

    const hasAudience = Array.isArray(audienceUids) && audienceUids.length > 0;
    const notificationDoc = await admin.firestore().collection("Notifications").add({
      title,
      message,
      audience: hasAudience ? "individual" : "all",
      audienceUids: hasAudience ? audienceUids : [],
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      sentBy: request.auth.uid,
    });

    logger.info("Push notification sent", {
      id: resJson.id,
      recipients: resJson.recipients,
      notificationDocId: notificationDoc.id,
      by: request.auth.uid,
    });
    return {
      success: true,
      id: resJson.id,
      recipients: resJson.recipients,
      notificationDocId: notificationDoc.id,
    };
  }
);
