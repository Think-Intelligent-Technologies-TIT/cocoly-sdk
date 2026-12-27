# Flutter mobile API

The Flutter host supplies a public `installationId`. The SDK detects Android or iOS, requests installation settings, creates an anonymous visitor session when the visitor starts a chat, and stores the opaque session token in platform secure storage. It does not need Firebase configuration or a website origin.

The server implementation is in `server/functions/src/api/mobile/mobile-chat.route.ts` and mounts at `/api/v1/mobile`. These routes are implemented and tested locally with the Firebase emulator. They are not deployed by this change.

## Routes

| Method | Path                                           | Purpose                                                                   |
| ------ | ---------------------------------------------- | ------------------------------------------------------------------------- |
| GET    | `/installations/{installationId}?platform=ios` | Public branding, intro, privacy notice, team, and capabilities            |
| POST   | `/sessions`                                    | Create an anonymous visitor session                                       |
| GET    | `/sessions/current`                            | Resume a stored session                                                   |
| POST   | `/sessions/rotate`                             | Rotate a bearer token                                                     |
| DELETE | `/sessions/current`                            | Revoke a visitor session                                                  |
| PATCH  | `/identity`                                    | Save visitor contact details with consent                                 |
| DELETE | `/identity`                                    | Remove visitor contact details and consent                                |
| GET    | `/messages`                                    | Read up to 50 public messages                                             |
| POST   | `/messages`                                    | Send text, an optional attachment or reply target, and an idempotency key |
| POST   | `/events`                                      | Stream authenticated change signals for active visitor sessions           |
| POST   | `/typing`                                      | Set or clear the visitor typing indicator                                 |
| POST   | `/presence`                                    | Refresh an active visitor session while chat is open                      |
| POST   | `/messages/{messageId}/component`              | Submit a native component response                                        |
| POST   | `/attachments`                                 | Upload one file, up to 10 MB                                              |
| GET    | `/messages/{messageId}/attachment`             | Download a session scoped attachment                                      |
| POST   | `/messages/{messageId}/ack`                    | Acknowledge delivery or reading                                           |
| POST   | `/calls`                                       | Start a visitor audio call after contact consent                          |
| GET    | `/calls/current`                               | Read the current active call                                              |
| GET    | `/calls/{callId}`                              | Read a call in this visitor conversation                                  |
| POST   | `/calls/{callId}/answer`                       | Accept an incoming call                                                   |
| GET    | `/calls/{callId}/media`                        | Receive short-lived room-scoped media credentials                         |
| POST   | `/calls/{callId}/end`                          | Hang up the call                                                          |

Authenticated routes require `Authorization: Bearer {sessionToken}` and the exact installation ID and platform used to create the session. The event stream instead receives up to 32 session tokens in its JSON POST body, validates every session before opening, and sends change hints without message contents. Each `changed` hint carries an authorized `chatId`, a `kind` (`messages`, `session`, `typing`, or `identity`), and a revision. Flutter reads message history only for `messages` hints and only for that chat. It sends its last handled revisions when reconnecting, so unchanged initial listener snapshots do not reload history. Public installation IDs are routing identifiers, not secrets. The server retains the existing visitor session rate limits and tenant checks. The Flutter package uses `flutter_secure_storage` for tokens and `file_picker` for system file and photo selection.

`POST /sessions` may include the previous visitor session token as a Bearer token. The server copies contact details only when that session belongs to the same installation, platform, and workspace and still has valid email consent. The response's `identityProvided` value tells the SDK whether to show the contact form in the new conversation.

For iOS sessions, authenticated downloads of WebM/Opus or Ogg voice notes return AAC in an M4A container (`audio/mp4`) under a `.m4a` filename. The original message metadata remains unchanged. The server invokes `ffmpeg` for this bounded conversion; no decoder is added to the Flutter package. The local conversion test passes, but `ffmpeg` availability on the deployed Node 24 runtime still needs verification. Other attachments retain their original bytes and type.

To reply to a public message in the same conversation, include its `messageId` as `replyToMessageId` in `POST /messages`. The returned message and subsequent reads include that ID so the native timeline can display the quoted message.

When an invitation opens a new chat with an AI greeting, the first message may include `initialGreetingPathname` (for example, `/products`). The server matches that path against the installation's current rule and persists only its configured greeting. A reply to the displayed greeting uses `replyToMessageId: "initial-greeting"` with the same path.

The Flutter transport watches the event stream while the foreground launcher or page is mounted and periodically refreshes if the stream is unavailable or the device has more than 32 stored conversations. The stream also emits an `installation_changed` hint when the channel, workspace, or organization configuration changes; Flutter reloads public settings without rereading conversations. The server watches only the latest updated public message per chat, rather than rebuilding a 50-message listener on each connection. Call hints update the local call state without a history read. `cocoly_chat` connects scoped media credentials to a native LiveKit room and call screen. Push notifications and signed customer identity remain to be implemented. The SDK does not use Firebase in the host app.
