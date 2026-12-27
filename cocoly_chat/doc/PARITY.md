# Flutter chat parity

The browser widget and dedicated public chat page in `web/app/pages/public-chat` are the behavior and visual references. Flutter renders its own native controls and assets.

## Implemented

- Native launcher, sheet, home, conversation list, message history, composer, team avatars, suggested questions, privacy notice, booking cards, navigation, expand control, and dedicated page.
- The installation's configured primary color styles the native launcher, invitation, chat actions, message bubbles, focus states, and selected controls. Flutter darkens bright colors for readable white text using the browser's color rule, and adjusts the launcher fill when needed so its white icon remains visible.
- The dedicated page keeps its compact native tabs on phones and shows the native sidebar beside the conversation from 768 px upward. Its wide layout places the privacy notice and Cocoly attribution below the conversation, matching the browser page.
- The native sheet uses the browser's compact 64 px header with an integrated drag handle; tapping the handle also closes it for accessibility. The dedicated host page keeps its optional close action.
- The launcher shows the installation's floating questions beside the bubble. Selecting one opens a new chat with an unsent composer draft; dismissing the questions persists for that installation on the device.
- Suggested questions and the privacy notice appear only before a new chat has message history; suggestions disappear while the visitor drafts a message or selects an attachment.
- The native composer opens a searchable emoji picker above its action button, with categories and skin tone choices. Selecting an emoji inserts it into the draft; tapping outside or pressing Escape closes the picker.
- Native invitation cards use the installation's assigned AI agent, messages, action buttons, and route rules. Exact paths outrank the longest path prefix and the Everywhere rule. Cards rotate messages, pause while a visitor types, and send questions into a new conversation.
- Opening an invitation or starting a new chat from the sheet or dedicated page shows the configured AI greeting when a page rule applies. The first visitor message includes the current page path so the server can persist that configured greeting with the message. Sending an invitation question and starting a call open without a greeting, as on the website.
- A new chat stays as a local draft until the visitor sends a message or shares identity for a call. Returning to an empty draft reuses it, so simply opening chat creates no server session or typing traffic.
- Unsent composer text and selected attachments stay scoped to their conversation when switching chats or reopening the widget sheet. The SDK clears a sent draft and removes temporary recorded voice files after delivery or when the owning controller closes.
- A new mobile session can inherit previously consented contact details from the same installation and platform, including when the visitor starts from the restored home view. Flutter checks whether the server carried them before skipping the contact form; if it could not connect, the unsent composer draft stays intact.
- The first-message form follows the configured name, email, and phone fields. Its phone country selector accepts a national number and submits a validated international number, matching the browser field without host app setup.
- Native file and photo selection with a 10 MB limit, attachment upload, authenticated download, image preview, and save action.
- The open native conversation plays the bundled incoming and successful-send cues at the browser's volume levels. It does not replay sounds from loaded history or messages received while the app is hidden.
- Voice notes can be recorded natively when the installation enables them. The composer displays a recording timer, level bars, cancel and stop actions, then previews the AAC/M4A attachment before sending. Recording is capped at four minutes and 10 MB. Native recording and playback passed iOS simulator integration tests.
- Photo attachments show authenticated inline thumbnails, cached for the preview action. Attachment tiles use the browser's photo, video, PDF, audio, and generic file labels and icons. Like the browser, video attachments download when tapped. Voice notes have a native player with play/pause, seek, remaining time, and download controls. Authenticated iOS downloads convert browser WebM/Opus and Ogg notes to AAC/M4A on the server, keeping the Flutter package small.
- Screen readers can seek voice notes by time and announce attachment preview or download actions with each file name.
- Public installation lookup, anonymous visitor sessions, first-message contact details, secure local session tokens, conversation restore, message sending with stable client IDs, conversation unread counts and read acknowledgements.
- The launcher loads its unread badge on mount and receives authenticated change signals while the host app is foregrounded, including when the sheet is closed. It refreshes every minute as a fallback. The open chat uses the same stream and falls back to periodic refresh if it is unavailable. Network refresh pauses while the app is hidden.
- Channel, workspace, and organization changes send a configuration hint to active mobile sessions. Flutter reloads installation branding, prompts, capabilities, and availability on that hint, with a five-minute refresh fallback.
- Native typing signals are sent while the visitor drafts a message, and teammate typing appears beneath the conversation with the same short expiry as website chat.
- An open remote conversation refreshes its visitor session every five minutes while the app is foregrounded. Local drafts and hidden apps send no heartbeat.
- Support away hours render on the native home view with return times in the workspace timezone; the SDK refreshes installation availability at the next scheduled change. Conversation headers use actual participants, teammate details, and a relative last-active label.
- Conversation state follows the browser: closed chats sit under a collapsible Previous conversations section, show a closed footer instead of a composer, and offer a new chat action. Human-controlled conversations show the teammate waiting state after the visitor sends, with human avatars only.
- Conversation rows use the browser's participant labels, grouped member and agent avatars, timestamps, unread counts, and closed markers. The native composer shows the consented visitor's first name, or You when contact details were shared without a name.
- Conversation rows and floating questions expose named screen reader actions. The row announcement includes its preview, unread count, closed state, and timestamp; the Previous conversations control announces whether it is expanded.
- The native timeline opens on the latest message and follows new messages while the visitor is near the bottom, preserving their scroll position while they read history.
- Visitors can long press a message to copy its text or reply, cancel the composer preview, and see the referenced message in the sent bubble. The mobile API validates reply targets within the current conversation.
- Message bubbles render the website's compact Markdown subset natively: headings, paragraphs, quotes, lists, rules, code, emphasis, and safe tappable links.
- Message rows show the sender label, native avatar, local time, and visitor delivery/read state. Agent and member avatar metadata comes from the same scoped message response as the browser chat.
- Teammate join notices use the scoped message response and appear in timestamp order among message rows, with the teammate avatar and centered notice used by the browser.
- Loading, error, optimistic send, and retry states. A failed message retry reuses its completed attachment upload, including if the picker has removed its temporary file. The example supports both local preview data and the public Cocoly installation ID.
- Native message components for quick replies, confirmations, forms, file requests, booking links, tickets, resources, resolution, and feedback. Responses use the visitor session and the same server validation as the browser chat.
- A message containing only a component displays the card centered, without an extra sender bubble, as on the website.
- Native audio calls are bundled in `cocoly_chat` and use LiveKit. The calling-enabled invitation and conversation header expose the action, and the package handles start, resume, answer, microphone mute, speaker route, and hangup. Authenticated live events surface incoming calls in the foreground, including when the launcher is closed; an open selected conversation also checks every five seconds as a fallback.
- The conversation introduction shows the AI agent before up to three teammates and offers an Audio call button below the avatars when calling is available, matching the browser placement.
- The optional native call page loops the bundled browser hold cue while a call is queued, offered, or waiting for AI readiness, and stops it on connection, hangup, or app backgrounding.
- The native call page uses the conversation's teammate or AI agent name and avatar, as the website does. Incoming call notifications carry the exact call ID; an ended or missing ring cannot create a new outgoing call.
- The call page marks its participant as a heading and announces changing call status and errors to screen readers.
- Local Flutter tests and a focused server emulator flow for installation lookup, session scoping, message sending, component responses, and revocation. With `COCOLY_FLUTTER_E2E=1`, the same flow also runs the real Flutter HTTP client against seeded emulator routes, covering session creation, send, restore, live updates, and revocation.
- iOS and Android simulator host integration tests open the native sheet, send through the example data source, close the sheet, and reopen that conversation from the dedicated page. Both simulators also pass native voice-note playback and bundled chat cue tests.

## Remaining parity work

- Signed host identity. Host apps with accounts must remove chat and call `revokeSessions` at logout; the launcher closes an open sheet when removed or when its installation changes.
- Push notifications and unread updates while the host app is suspended.
- Real two-device call media, full accessibility review, and broader iOS and Android device validation.

The new server routes are local until deployed. The live Cocoly installation ID is available in the example, but production mobile routes cannot be used until that deployment.
