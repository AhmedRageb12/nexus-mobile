const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {defineSecret} = require("firebase-functions/params");
const {initializeApp} = require("firebase-admin/app");
const {FieldValue, getFirestore} = require("firebase-admin/firestore");
const {getMessaging} = require("firebase-admin/messaging");
const {RtcRole, RtcTokenBuilder} = require("agora-token");

initializeApp();

const agoraAppId = defineSecret("AGORA_APP_ID");
const agoraAppCertificate = defineSecret("AGORA_APP_CERTIFICATE");

exports.createAgoraToken = onCall(
    {secrets: [agoraAppId, agoraAppCertificate]},
    async (request) => {
      if (!request.auth) {
        throw new HttpsError("unauthenticated", "Sign in before starting a call.");
      }
      const callId = request.data?.callId;
      if (typeof callId !== "string" || !/^[a-zA-Z0-9]{20}$/.test(callId)) {
        throw new HttpsError("invalid-argument", "Invalid call session.");
      }
      const call = await getFirestore().collection("calls").doc(callId).get();
      const callData = call.data();
      if (!callData ||
          callData.channelId !== callId ||
          !callData.members?.includes(request.auth.uid) ||
          !["ringing", "active"].includes(callData.status)) {
        throw new HttpsError("permission-denied", "You cannot join this call.");
      }
      const channelId = callData.channelId;
      const appId = agoraAppId.value();
      const certificate = agoraAppCertificate.value();
      if (!appId || !certificate) {
        throw new HttpsError("failed-precondition", "Agora is not configured.");
      }
      const expiresAt = Math.floor(Date.now() / 1000) + 3600;
      const token = RtcTokenBuilder.buildTokenWithUid(
          appId,
          certificate,
          channelId,
          0,
          RtcRole.PUBLISHER,
          expiresAt,
      );
      return {appId, token};
    },
);

exports.notifyIncomingCall = onDocumentCreated("calls/{callId}", async (event) => {
  const call = event.data.data();
  const tokenDocument = await getFirestore()
      .collection("users")
      .doc(call.recipientId)
      .collection("private")
      .doc("notifications")
      .get();
  const token = tokenDocument.data()?.fcmToken;
  if (!token) return;
  await getMessaging().send({
    token,
    notification: {
      title: "Incoming Nexus call",
      body: `${call.callerName || "Someone"} is calling you`,
    },
    data: {type: "call", callId: event.params.callId},
    android: {priority: "high"},
    apns: {payload: {aps: {sound: "default", "content-available": 1}}},
  });
});

exports.notifyChatRecipient = onDocumentCreated(
    "directMessages/{conversationId}/messages/{messageId}",
    async (event) => {
      const message = event.data.data();
      const chatSnapshot = await getFirestore()
          .collection("directMessages")
          .doc(event.params.conversationId)
          .get();
      const members = chatSnapshot.data()?.members ?? [];
      const recipients = members.filter((uid) => uid !== message.senderId);
      if (recipients.length === 0) return;

      const users = await Promise.all(recipients.map(async (uid) => ({
        uid,
        snapshot: await getFirestore()
            .collection("users")
            .doc(uid)
            .collection("private")
            .doc("notifications")
            .get(),
      })));
      const targets = users
          .map(({uid, snapshot}) => ({uid, token: snapshot.data()?.fcmToken}))
          .filter((target) => target.token);
      if (targets.length === 0) return;

      const sender = await getFirestore()
          .collection("users")
          .doc(message.senderId)
          .get();
      const senderName = sender.data()?.username ?? "Nexus member";
      const body = message.text || "Shared an image";
      const response = await getMessaging().sendEachForMulticast({
        tokens: targets.map((target) => target.token),
        notification: {title: senderName, body: body.slice(0, 120)},
        data: {conversationId: event.params.conversationId},
        android: {priority: "high"},
        apns: {payload: {aps: {sound: "default"}}},
      });

      if (response.failureCount > 0) {
        const failures = response.responses.filter((result) => !result.success);
        console.warn(`Failed to deliver ${failures.length} Nexus chat notifications.`);
      }
      const messageRef = getFirestore()
          .collection("directMessages")
          .doc(event.params.conversationId)
          .collection("messages")
          .doc(event.params.messageId);
      await Promise.all(response.responses.map((result, index) => {
        if (!result.success) return Promise.resolve();
        return messageRef.update({
          deliveredTo: FieldValue.arrayUnion(targets[index].uid),
        });
      }));
    },
);

exports.notifyCommunityMembers = onDocumentCreated(
    "communities/{communityId}/channels/{channelId}/messages/{messageId}",
    async (event) => {
      const message = event.data.data();
      const members = await getFirestore()
          .collection("communities")
          .doc(event.params.communityId)
          .collection("members")
          .get();
      const recipients = members.docs
          .map((member) => member.id)
          .filter((uid) => uid !== message.senderId);
      if (recipients.length === 0) return;

      const users = await Promise.all(recipients.map(async (uid) => ({
        uid,
        snapshot: await getFirestore()
            .collection("users")
            .doc(uid)
            .collection("private")
            .doc("notifications")
            .get(),
      })));
      const targets = users
          .map(({uid, snapshot}) => ({uid, token: snapshot.data()?.fcmToken}))
          .filter((target) => target.token);
      if (targets.length === 0) return;

      const sender = await getFirestore()
          .collection("users")
          .doc(message.senderId)
          .get();
      const title = `#${event.params.channelId} · @${sender.data()?.username ?? "member"}`;
      const body = message.text || "Shared an image";
      for (let offset = 0; offset < targets.length; offset += 500) {
        const batch = targets.slice(offset, offset + 500);
        const response = await getMessaging().sendEachForMulticast({
          tokens: batch.map((target) => target.token),
          notification: {title, body: body.slice(0, 120)},
          data: {
            communityId: event.params.communityId,
            channelId: event.params.channelId,
          },
          android: {priority: "high"},
          apns: {payload: {aps: {sound: "default"}}},
        });
        if (response.failureCount > 0) {
          console.warn(
              `Failed to deliver ${response.failureCount} community notifications.`,
          );
        }
      }
    },
);
