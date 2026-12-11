"""Generate the Nexus technical project report. Not part of the app."""

from pathlib import Path

from fpdf import FPDF

OUT = Path(__file__).with_name("Nexus_Technical_Project_Report.pdf")
FONT = Path(r"C:\Windows\Fonts\arial.ttf")
FONT_B = Path(r"C:\Windows\Fonts\arialbd.ttf")


class Report(FPDF):
    def header(self):
        if self.page_no() == 1:
            return
        self.set_font("Arial", "", 9)
        self.set_text_color(90, 90, 110)
        self.cell(0, 8, "Nexus Mobile  |  Technical Project Report", align="L")
        self.cell(0, 8, str(self.page_no()), align="R", new_x="LMARGIN", new_y="NEXT")
        self.set_draw_color(210, 206, 230)
        self.line(self.l_margin, self.get_y(), self.w - self.r_margin, self.get_y())
        self.ln(4)

    def footer(self):
        self.set_y(-14)
        self.set_font("Arial", "", 8)
        self.set_text_color(120, 120, 135)
        self.cell(0, 8, "Nexus 1.0.3+4  ·  Flutter 3.50.0  ·  Dart 3.14.0  ·  11 December 2026", align="C")

    def h1(self, text):
        self.ln(2)
        self.set_font("Arial", "B", 14)
        self.set_text_color(55, 40, 120)
        self.multi_cell(0, 8, text)
        self.set_draw_color(92, 70, 180)
        self.set_line_width(0.4)
        self.line(self.l_margin, self.get_y(), self.l_margin + 42, self.get_y())
        self.ln(3)

    def h2(self, text):
        self.ln(1)
        self.set_font("Arial", "B", 12)
        self.set_text_color(30, 30, 40)
        self.multi_cell(0, 7, text)
        self.ln(1)

    def p(self, text):
        self.set_font("Arial", "", 10.5)
        self.set_text_color(28, 28, 34)
        self.multi_cell(0, 5.4, text)
        self.ln(2)

    def bullet(self, text):
        self.set_font("Arial", "", 10.5)
        self.set_text_color(28, 28, 34)
        self.multi_cell(0, 5.3, "•  " + text)
        self.ln(0.6)

    def table(self, headers, rows, widths):
        self.set_font("Arial", "B", 8.5)
        self.set_fill_color(55, 40, 120)
        self.set_text_color(255, 255, 255)
        line_h = 5.2
        for header, width in zip(headers, widths):
            self.cell(width, 7, header, border=0, fill=True)
        self.ln()
        self.set_font("Arial", "", 8)
        self.set_text_color(28, 28, 34)
        fill = False
        for row in rows:
            # Measure wrapped height from the longest cell.
            heights = []
            for text, width in zip(row, widths):
                lines = self.multi_cell(width, line_h, text, dry_run=True, output="LINES")
                heights.append(max(1, len(lines)) * line_h)
            row_h = max(heights) + 1.4
            if self.get_y() + row_h > self.h - 18:
                self.add_page()
                self.set_font("Arial", "B", 8.5)
                self.set_fill_color(55, 40, 120)
                self.set_text_color(255, 255, 255)
                for header, width in zip(headers, widths):
                    self.cell(width, 7, header, border=0, fill=True)
                self.ln()
                self.set_font("Arial", "", 8)
                self.set_text_color(28, 28, 34)
            y = self.get_y()
            x = self.l_margin
            if fill:
                self.set_fill_color(244, 242, 250)
            else:
                self.set_fill_color(255, 255, 255)
            for text, width in zip(row, widths):
                self.set_xy(x, y)
                self.rect(x, y, width, row_h, style="F")
                self.multi_cell(width, line_h, text)
                x += width
            self.set_xy(self.l_margin, y + row_h)
            fill = not fill
        self.ln(3)


def build():
    pdf = Report(format="A4")
    pdf.set_auto_page_break(auto=True, margin=16)
    pdf.set_margins(16, 16, 16)
    pdf.add_font("Arial", "", str(FONT))
    pdf.add_font("Arial", "B", str(FONT_B))
    pdf.add_page()

    pdf.set_fill_color(55, 40, 120)
    pdf.rect(0, 0, 210, 42, style="F")
    pdf.set_xy(16, 12)
    pdf.set_font("Arial", "B", 20)
    pdf.set_text_color(255, 255, 255)
    pdf.cell(0, 10, "Nexus Mobile", new_x="LMARGIN", new_y="NEXT")
    pdf.set_x(16)
    pdf.set_font("Arial", "", 12)
    pdf.cell(0, 7, "Technical Project Report", new_x="LMARGIN", new_y="NEXT")
    pdf.set_xy(16, 46)
    pdf.set_text_color(28, 28, 34)
    pdf.set_font("Arial", "", 10.5)
    pdf.multi_cell(
        0,
        5.4,
        "Real-time community application for gamers and developers. "
        "Flutter client, Riverpod state, Firebase Authentication, and Cloud Firestore. "
        "Report date: 11 December 2026. Application version: 1.0.3+4.",
    )
    pdf.ln(2)

    pdf.h1("1. Implemented features")
    pdf.p(
        "Nexus is a signed-in community client. It does not ship seeded users, demo conversations, "
        "or generated chat. If Firebase is not configured, every account-backed screen explains that "
        "setup is required instead of showing sample content."
    )
    pdf.h2("Accounts")
    pdf.bullet("Email and password sign-up and sign-in, plus Google sign-in.")
    pdf.bullet("Unique public username, 3-20 characters, starting with a letter, then letters, digits, or underscores. Matching is case-insensitive.")
    pdf.bullet("Profile document and username claim are written in one Firestore transaction. If the username is taken, the new Auth user is deleted so a half-created account is not left behind.")
    pdf.bullet("Sign-out. Auth errors are mapped to short messages for a wrong password, an email already in use, a weak password, an offline device, a rules rejection, and a taken username.")
    pdf.h2("Communities")
    pdf.bullet("Create a public community or an invite-only community. Creation writes the community, the owner membership, the user's membership index, and a #general channel in one batch. Invite-only communities also store an 8-character code.")
    pdf.bullet("Browse public communities and join them. Join an invite-only community with a code.")
    pdf.bullet("The owner can promote or demote admins, remove members, and delete the community. Owners and admins can create and delete channels and moderate messages. Members can leave.")
    pdf.bullet("Lists show a loading state, a timed retry if Firebase does not respond, and an error card with the Firebase error code.")
    pdf.h2("Direct and channel messages")
    pdf.bullet("Search for an exact username and open a persistent one-to-one conversation.")
    pdf.bullet("Send, edit, and delete your own text messages. Typing state and read receipts are stored on the conversation.")
    pdf.bullet("Share a JPEG, PNG, or WebP photo. The bytes are compressed into the message document and rejected above 500 KB, so chat media does not need a Storage bucket.")
    pdf.bullet("While the app is open, a snackbar announces a new direct message or a new message in a joined community channel. The first snapshot is treated as history, so existing messages do not notify.")
    pdf.h2("Calls")
    pdf.bullet("From a direct conversation the user can start an audio or video call. The Calls tab lists recent call documents.")
    pdf.bullet("Signaling is simulated in Firestore: ringing, answer, decline, active, mute per participant, and hang-up. The client does not send or receive audio or video.")
    pdf.bullet("An incoming call dialog appears only when both people have Nexus open. If the caller ends or the other person declines, the dialog closes.")
    pdf.h2("Profile and other code")
    pdf.bullet("Profile shows the Firestore display name, username, email, and photo, and explains that background push is not configured.")
    pdf.bullet("On-device text recognition uses ML Kit on a photo chosen from the gallery. Empty results and picker or recognizer failures are shown in the UI.")
    pdf.bullet("A Dio client can search public GitHub repositories (game development, Flutter, and open-source games) and maps timeouts, offline errors, and rate limits to typed exceptions. That client is not shown on the Communities screen.")
    pdf.bullet("Cloud Functions in functions/index.js can mint an Agora token and send FCM messages for calls, direct chats, and channel messages. The running client does not request those tokens or register an FCM token, which matches the in-app notification design.")
    pdf.bullet("Firestore persistence is enabled so cached data can stay visible and supported writes can queue until the device reconnects.")

    pdf.h1("2. Application flow and screen navigation")
    pdf.p(
        "main() initializes Flutter, then tries Firebase.initializeApp for at most 8 seconds and turns on Firestore persistence. "
        "Success or failure is passed into NexusApp through firebaseReadyProvider. The home widget is MainShell."
    )
    pdf.p(
        "MainShell keeps four pages and switches them with a bottom navigation bar. The selected index lives in tabProvider. "
        "There is no named route table; pushed screens use MaterialPageRoute."
    )
    pdf.table(
        ["From", "Action", "Opens"],
        [
            ["App start", "Firebase ready or not", "MainShell, Communities tab"],
            ["Any tab, signed out", "Sign in button when Firebase is ready", "AuthScreen"],
            ["AuthScreen", "Successful sign-in or sign-up", "Pops back to the current tab"],
            ["Communities", "Open a community card", "CommunityDetailScreen"],
            ["Community detail", "Tap a text channel", "ChannelChatScreen"],
            ["Messages", "Open a search result or saved chat", "ChatScreen"],
            ["ChatScreen", "Audio or video button", "CallScreen (outgoing)"],
            ["Any tab, app open", "Firestore call status is ringing for this user", "Incoming-call dialog, then CallScreen"],
            ["Calls tab", "Signed in", "Recent calls list from the calls collection"],
            ["Profile", "Read text from an image", "System photo picker, then recognized text on the same screen"],
        ],
        [42, 78, 58],
    )
    pdf.p(
        "Signed-out Communities, Messages, and Profile screens show SignInPrompt. If Firebase failed to start, the prompt has no sign-in button and tells the user to follow README.md. "
        "The Calls tab uses the same two states with its own copy. Community, chat, and call actions that need a user are unreachable until sign-in succeeds."
    )
    pdf.p(
        "Foreground notifications are owned by MainShell, not by the chat screens. It subscribes to auth changes, then to the user's call documents, direct-message conversation summaries, and each joined community's channel summaries."
    )

    pdf.h1("3. Project architecture and folder structure")
    pdf.p(
        "The UI is Flutter with Material widgets from the material_ui package. Riverpod provides services and the selected tab. "
        "Screens talk to services; services talk to Firebase, the image encoder, or GitHub. Models are plain Dart objects parsed from Firestore or JSON."
    )
    pdf.table(
        ["Path", "Role"],
        [
            ["lib/main.dart", "Firebase startup, persistence, NexusApp, theme"],
            ["lib/providers/app_providers.dart", "Service providers and tab index"],
            ["lib/models/", "User, community, channel, message, conversation, GitHub repository"],
            ["lib/services/firebase_services.dart", "AuthService and CallService"],
            ["lib/services/community_service.dart", "Communities, membership, channels, direct and channel messages"],
            ["lib/services/github_repository_service.dart", "Dio client for the GitHub search API"],
            ["lib/services/ocr_service.dart", "ML Kit text recognition"],
            ["lib/screens/", "Shell, auth, communities, chats, calls, profile"],
            ["lib/widgets/", "Message bubble, avatar, sign-in prompt, section title"],
            ["lib/utils/", "Theme, username rules, inline image codec"],
            ["firestore.rules", "Security rules for every collection the client writes"],
            ["storage.rules", "Storage rules; chat photos are not uploaded there"],
            ["functions/", "Optional Node.js functions for Agora and FCM"],
            ["test/", "Widget and unit tests"],
            ["android/, ios/, web/, windows/, linux/, macos/", "Flutter platform runners"],
        ],
        [78, 100],
    )
    pdf.p(
        "Data layout: users/{uid} holds the public profile; usernames/{username} is the unique claim; "
        "users/{uid}/communities/{communityId} is that user's membership index; communities/{id} plus members, channels, and messages hold the server; "
        "communityInvites/{code} maps a code to an invite-only community; directMessages/{sortedUidPair}/messages holds private chat; "
        "calls/{callId} holds signaling. Direct and channel photos are data URIs on the message, capped at 500 KB."
    )
    pdf.p(
        "lib/firebase_options.dart, google-services.json, GoogleService-Info.plist, .firebaserc, keystores, .env files, and service-account JSON are gitignored. "
        "build/, .dart_tool/, and functions/node_modules/ are also ignored."
    )

    pdf.h1("4. Brief explanations of key logic")
    pdf.h2("Username claim")
    pdf.p(
        "normalizeUsername trims and lowercases. isValidUsername checks ^[a-z][a-z0-9_]{2,19}$. "
        "AuthService._saveProfile runs a transaction that reads the profile and the usernames/{name} document. "
        "If another uid already owns the name, it throws UsernameAlreadyTaken. Otherwise it writes the claim and the profile together. "
        "Google sign-in, which has no chosen username, builds a candidate from the display name or email plus a short uid suffix, then uses the same transaction."
    )
    pdf.h2("Community creation and invites")
    pdf.p(
        "createCommunity rejects an empty name, a name longer than 60 characters, or a description longer than 240 characters. "
        "A batch then creates the community (visibility public or invite), the owner member, the user index, and the general channel. "
        "Invite codes use a secure random alphabet that omits easily confused characters. joinByInvite looks up communityInvites/{code} and refuses a missing or non-invite document before _addMembership runs inside a transaction."
    )
    pdf.h2("Messages, images, and notifications")
    pdf.p(
        "Conversation ids are the two uids sorted and joined with an underscore, so both people address the same document. "
        "sendDirectMessage and sendChannelMessage write the message and update lastMessage, lastMessageSenderId, and lastMessageId. "
        "MainShell remembers those ids from the first snapshot and only notifies when a later id belongs to someone else. "
        "InlineImageData.encode accepts image/jpeg, image/png, and image/webp, refuses empty or oversized bytes, and refuses a data URI longer than 700,000 characters."
    )
    pdf.h2("Call signaling")
    pdf.p(
        "CallService.createCall writes status ringing, both member ids, call type, and a mutedBy map. "
        "The recipient's MainShell query finds recipientId equal to the signed-in user and status ringing, then shows a dialog. "
        "Answer sets status to active and opens CallScreen. Decline sets declined if the document is still ringing. "
        "CallScreen listens to the same document: active starts a local timer, mutedBy updates the mute icons, and ended or declined closes the screen. "
        "A listener error sets the message 'Call updates stopped. Check your connection.'"
    )
    pdf.h2("GitHub client")
    pdf.p(
        "GitHubRepositoryService.fetchProjects calls GET /search/repositories with an 8 second connect and receive timeout. "
        "A connection error becomes GitHubOfflineException, HTTP 403 or 429 becomes GitHubRateLimitException, and a timeout becomes TimeoutException. "
        "GitHubRepository.fromJson throws FormatException when required fields are missing."
    )
    pdf.h2("Rules")
    pdf.p(
        "firestore.rules require a signed-in user for reads of profiles and communities. Username documents cannot be listed or deleted. "
        "Community writes check owner, admin, or member, and block changes while a community is deleting. "
        "Direct messages and calls require the user id to be in members. Inline photo size is constrained in the rules as well as in the client."
    )

    pdf.h1("5. Testing results")
    pdf.p(
        "The checks below were run in this project on 11 December 2026 with Flutter 3.50.0 (stable) and Dart 3.14.0 on Windows 10."
    )
    pdf.h2("Automated suite")
    pdf.bullet("flutter test: 8 tests passed, 0 failed. Runtime about 2 seconds after load.")
    pdf.bullet("flutter analyze: No issues found (about 4.4 seconds).")
    pdf.table(
        ["Test", "What it checks", "Result"],
        [
            ["username normalization", "Trims and lowercases NexusDev to nexusdev, then accepts it", "Pass"],
            ["username validation", "Accepts dev_42. Rejects a leading digit, length 2, a hyphen, and a handle over 20 characters", "Pass"],
            ["inline image round-trip", "Encodes PNG bytes to a data URI and decodes the same bytes", "Pass"],
            ["inline image size", "A payload of maxBytes + 1 throws FormatException", "Pass"],
            ["inline image type", "image/heic throws FormatException", "Pass"],
            ["GitHub parse", "Maps name, full_name, stars, and language from a search item", "Pass"],
            ["GitHub parse failure", "An empty JSON object throws FormatException", "Pass"],
            ["startup widget", "With Firebase left unconfigured, the Communities tab shows 'Connect Nexus to Firebase' and does not show 'Public directory'", "Pass"],
        ],
        [38, 108, 32],
    )
    pdf.h2("Feature, error, and offline cases")
    pdf.p(
        "The widget and unit tests above were executed. The rows marked 'Code path' are the handlers implemented in the client. "
        "They were reviewed against the source for this report. They were not re-run against a live two-account Firebase project in this session, "
        "because that needs deployed rules and two signed-in devices. Offline behavior also depends on the Firestore SDK persistence cache."
    )
    pdf.table(
        ["Case", "Expected behavior", "Evidence"],
        [
            ["Firebase not configured", "Setup prompt, no demo people, sign-in button hidden", "Widget test, pass"],
            ["Invalid username on sign-up", "Form error before any network call; service also throws FormatException", "Unit test plus AuthScreen validator"],
            ["Username already taken", "SnackBar: that username is already in use. New Auth user is deleted", "Code path in AuthService and AuthScreen"],
            ["Wrong password or invalid credential", "SnackBar that the email and password did not work", "Code path"],
            ["Email already in use", "SnackBar that an account already uses this email", "Code path"],
            ["Weak password", "SnackBar asking for at least 6 characters", "Code path; form also checks length"],
            ["Auth while offline", "SnackBar: you seem to be offline", "Code path on network-request-failed"],
            ["Rules reject account setup", "SnackBar telling the user to deploy the Nexus rules", "Code path on permission-denied"],
            ["Community list error", "Error card with the Firebase code and Try again", "Code path"],
            ["Community list stall", "Loading card, then a timeout message and Try again", "Code path in _CommunityLoading"],
            ["Bad invite code", "StateError surfaced as could not join", "Code path"],
            ["Search your own username", "SnackBar: that is your own username", "Code path"],
            ["Username search failure", "Could not search usernames. Check your connection.", "Code path"],
            ["Open conversation failure", "Could not open this conversation. Check your connection.", "Code path"],
            ["Chat rules rejection", "Firebase rules blocked this chat. Deploy the current Firestore rules.", "Code path"],
            ["Firestore unavailable", "Firebase is unavailable. Check your connection and retry.", "Code path"],
            ["Image over 500 KB or unsupported type", "Encode throws; chat shows could not share that image", "Unit tests for the encoder; UI code path"],
            ["Photo picker failure", "Could not open your photos", "Code path on profile and chat"],
            ["OCR finds no text", "No readable text found in this image", "Code path"],
            ["OCR failure", "Could not read text from that image", "Code path"],
            ["Call without sign-in or Firebase", "Sign in and connect Firebase to start a simulated call", "Code path"],
            ["Call document missing or no longer ringing", "This call is no longer available, then the call is closed", "Code path"],
            ["Call listener error", "Call updates stopped. Check your connection.", "Code path"],
            ["Mute or hang-up write fails", "SnackBar asking the user to try again", "Code path"],
            ["Call history query fails", "Call history could not be loaded. Check your connection and retry.", "Code path"],
            ["GitHub offline, timeout, or HTTP 403/429", "GitHubOfflineException, TimeoutException, or GitHubRateLimitException", "Code path; parser tests pass"],
            ["Sign-out failure", "Could not sign out", "Code path"],
            ["Firestore persistence", "Cached reads remain available and supported writes retry after reconnect", "Enabled in main(); SDK behavior, not a local unit test"],
        ],
        [48, 78, 52],
    )
    pdf.h2("Limits of this test run")
    pdf.bullet("No Firebase Emulator rules suite was executed, so security-rule allow and deny cases are specified in firestore.rules but not measured here.")
    pdf.bullet("No second device was used, so incoming-call dialogs, read receipts, and two-user chat delivery were not observed live.")
    pdf.bullet("Image picking and ML Kit are platform features. The web target cannot stand in for those tests. The widget test covers the unconfigured shell only.")
    pdf.bullet("functions/index.js was not deployed or invoked. The client path under test is in-app signaling and in-app snackbars.")
    pdf.p(
        "Recommended follow-up before a public launch: deploy the included rules, run the Firebase Emulator Suite, and repeat sign-up, invite join, chat, image send, and a simulated call with two accounts, once online and once after toggling airplane mode."
    )

    pdf.output(str(OUT))
    print(OUT)


if __name__ == "__main__":
    build()
