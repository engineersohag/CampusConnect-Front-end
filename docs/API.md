# Sutro API for Laravel

The app makes every call below, and the Laravel project in the `campus-connect` repository answers them all under `/api/v1`. Build the app with the address of that server:

```
flutter build apk --dart-define=API_BASE_URL=https://api.example.com/api/v1
```

`lib/data/sample/sample_backend.dart` answers the same calls inside the app, for the sample version and the tests. `lib/data/repositories.dart` holds every call the app makes.

## Rules for every call

- **Login:** `Authorization: Bearer <token>` (Laravel Sanctum works well). `/auth/*`, `/meta` and `/config` need no token.
- **Success:** `{"data": ...}`. Paged lists add `"meta": {"next_cursor": "abc", "total": 120}`; `next_cursor` is `null` (or a string) and comes back as `?cursor=abc`.
- **Errors:** Laravel's own format, `{"message": "...", "errors": {"email": ["..."]}}`. The app shows `message` for 4xx. It never shows the text of a 5xx.
- **401** logs the member out. **422** is for wrong input. **404** is for something that is gone.
- **Dates** are ISO 8601 in UTC. Ids are integers. Addresses of pictures and videos are full `https` links.
- **Blank query values** are not sent.
- **Check every rule on the server too.** The app hides screens from unverified members, but only the server can enforce it: until a member may enter, answer 403 to everything except `/me`, `/me/email/*`, `/me/roll/*`, `/me/review`, `/auth/*`, `/meta` and `/config`.

Who may enter: everyone needs `email_verified`; a student also needs `roll_verified`; a teacher also needs `verified`. Alumni need only the email.

## Login and sign up

| Call | Sends | Returns in `data` |
|---|---|---|
| `POST /auth/login` | `by` (`email` or `roll`), `login`, `password` | `token`, `user` (Me) |
| `POST /auth/google` | `id_token` from Google | `token`, `user`. Answer **404** when the account is new; the app then opens the sign up form |
| `POST /auth/register` | `role`, `name`, `institute`, `technology`, `email`, `password` or `google_id_token`. Student: `session`, `roll`. Teacher: `position`, `teacher_id`. Alumni: `passing_year`, and optional `roll`, `job_title`, `company`, `district` | `token`, `user` |
| `POST /auth/password/forgot` | `login` (email or roll) | `masked_email` |
| `POST /auth/password/reset` | `login`, `code`, `password` | nothing |
| `POST /auth/logout` | nothing | nothing |

Limit login and code tries (Laravel `throttle`). Codes have 6 digits and work for 10 minutes. With `google_id_token` the email counts as verified; check the token on the server.

## Me

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /me` | nothing | Me |
| `PATCH /me` | any of `name`, `headline`, `about`, `city`, `job_title`, `company`, `skills`, `open_to_work`, `open_to_mentoring`, `avatar_id`, `cover_id` | Me |
| `DELETE /me` | nothing | nothing. Deletes the account |
| `POST /me/email/send-code` | nothing | nothing |
| `POST /me/email/verify` | `code` | Me |
| `POST /me/roll/verify` | `roll`, `registration_no` | Me, or 422 when the roll list has no match |
| `POST /me/review` | `purpose` (`roll`, `alumni`, `teacher`), `document_type`, `media_id`, `roll`, `note` | Me with `review_status: pending` |
| `POST /me/celebration/seen` | nothing | nothing |
| `GET /me/settings` | nothing | `notify_messages`, `notify_comments`, `notify_groups`, `only_connections_message`, `video_wifi_only`, `personal_ads` (true or false), `language` (`en`, `bn`) |
| `PATCH /me/settings` | any setting above | all settings |
| `GET /me/saved` | `type` (`video` or `post`), `cursor` | Posts, paged |
| `GET /counts` | nothing | `notifications`, `chats` (unread numbers) |

Semesters change on the server: on the start date set by admins (now 1 February and 1 August) add one to every student's `semester`, set `celebration`, and send a `semester` notification. After the 8th, change `role` to `alumni` and set `celebration` to `alumni`.

## Lists and switches

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /meta` | nothing | `institutes`, `technologies`, `sessions`, `positions`, `districts` (lists of text) |
| `GET /config` | nothing | `ads`: `enabled`, `max_per_day`, `places` (`feed`, `video`, `search`, `alumni`, `groups`), `feed_first_after`, `feed_every`, `rating` (`G`, `PG`, `T`, `MA`). `login`: `google`, `email`, `roll` (true or false). `max_video_mb`, `max_photo_mb`, `story_hours`. The app uses its own defaults for anything missing |

## Posts

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /feed` | `cursor` | Posts, paged |
| `GET /users/{id}/posts` | `cursor` | Posts, paged. Without what they wrote in groups and communities |
| `GET /groups/{id}/posts` | `cursor` | Posts, paged, pinned first |
| `GET /communities/{id}/posts` | `category` (`notice`, `help`, `job`, `event`), `cursor` | Posts, paged |
| `POST /posts` | `text`, `audience` (`everyone`, `institute`, `connections`), `media_ids`, `poll` (`question`, `options`), `shared_post_id`, `group_id`, `community_id`. An event (`category: event`, in a group or community) also `event_at`, `event_place`. In a community also `category` (`help`, `job`, `notice`, `event`) and `title` | Post. `status` is `waiting` when a group admin has to approve it first |
| `GET /posts/{id}` | nothing | Post |
| `PATCH /posts/{id}` | `text`, and `title` for a notice or an event, `event_at` and `event_place` for an event | Post with `edited: true`. Only the author. In a group that checks posts `status` is `waiting` again |
| `DELETE /posts/{id}` | nothing | nothing. The author, or who runs the group or community |
| `PUT /posts/{id}/pin` | `pinned` | Post. Only who runs the group or community |
| `PUT /posts/{id}/event-answer` | `answer` (`going`, `interested`) or `null` | Post |
| `GET /posts/{id}/event-answers` | `cursor` | list of `user`, `answer`, paged with `total` |
| `GET /videos` | `cursor` | Posts with a video, paged |
| `GET /events` | `cursor` | Events of my groups and communities that are still to come, the nearest first, paged |
| `PUT /posts/{id}/reaction` | `type` or `null` to take it back | nothing |
| `GET /posts/{id}/reactions` | `cursor` | list of `user`, `type`, paged with `total` |
| `PUT /posts/{id}/save` | `saved` | nothing |
| `POST /posts/{id}/hide` | nothing | nothing |
| `POST /posts/{id}/report` | `reason` | nothing |
| `POST /posts/{id}/vote` | `option_id` | Post |
| `POST /posts/{id}/send` | `user_id` | nothing. Sends the post in a private chat |
| `GET /posts/{id}/comments` | `cursor` | Comments, paged |
| `POST /posts/{id}/comments` | `text`, `parent_id` | Comment |
| `PUT /comments/{id}/like` | `liked` | nothing |
| `PATCH /comments/{id}` | `text` | Comment with `edited: true`. Only the writer |
| `DELETE /comments/{id}` | nothing | nothing. The writer of the comment or of the post. Its replies go too |
| `GET /videos/{id}` | nothing | Video. Adds one view |

## Stories

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /stories` | nothing | Story list items that are still live (`story_hours` in `/config`) |
| `POST /stories` | `background` (`blue`, `gold`, `teal`, `black`), `media_id`, `layout` (see Story list item). `text` instead of `layout` still works | nothing |
| `POST /stories/{id}/seen` | nothing | nothing |
| `GET /stories/{id}/viewers` | `cursor` | list of `user`, `liked`, paged with `total`. Only for the maker. The maker's own stories also have `views_count` in `GET /stories` |
| `PUT /stories/{id}/like` | `liked` | nothing |
| `POST /stories/{id}/reply` | `text` | nothing. Goes to the private chat |
| `DELETE /stories/{id}` | nothing | nothing |

## People

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /users/{id}` | nothing | User with `connection_path` |
| `GET /connections` | `status` (`received` or `connected`) | Users, paged with `total` |
| `GET /suggestions` | nothing | Users, paged |
| `GET /alumni` | `q`, `technology`, `passing_year`, `my_institute` (1), `cursor` | Users, paged |
| `PUT /users/{id}/connection` | `action` (`request`, `cancel`, `accept`, `ignore`, `remove`) | `connection` |
| `PUT /users/{id}/follow` | `following` | nothing |
| `PUT /users/{id}/mute` | `muted` | nothing |
| `PUT /users/{id}/block` | `blocked` | nothing. Ends the connection and hides the two from each other |
| `GET /me/blocked` | nothing | Users I blocked |
| `GET /users/{id}/photos` | `cursor` | list of `id`, `type`, `url`, `post_id`, paged, newest first. Not from groups and communities |
| `POST /users/{id}/report` | `reason` | nothing |
| `GET /search` | `q` | `people`, `groups`, `videos`, `posts` (four lists) |

## Groups and communities

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /groups` | `scope` (`mine` or `suggested`) | Groups. Never suggest a hidden group |
| `POST /groups` | `name`, `about`, `privacy`, `with_chat`, `cover_id` | Group |
| `GET /groups/{id}` | nothing | Group |
| `PATCH /groups/{id}` | `name`, `about`, `approve_posts`, `teachers_only`, `cover_id` (`null` removes the cover) | Group |
| `POST /groups/{id}/join` | nothing | Group. Private: asks, a second call takes the request back |
| `POST /groups/{id}/leave` | nothing | nothing |
| `GET /groups/{id}/members` | nothing | list of `user`, `role` (`admin`, `moderator`, `member`) |
| `PUT /groups/{id}/members/{userId}` | `role` (`admin`, `moderator`, `member`) | nothing. Only a group admin |
| `DELETE /groups/{id}/members/{userId}` | nothing | nothing. A moderator can remove only normal members |
| `GET /groups/{id}/requests` | nothing | Users who asked to join |
| `PUT /groups/{id}/requests/{userId}` | `approve` | nothing |
| `GET /groups/{id}/waiting` | nothing | Posts that wait for a group admin, oldest first. Only for the group's admins and moderators |
| `PUT /groups/{id}/waiting/{postId}` | `approve` | nothing. A refused post is deleted |
| `POST /groups/{id}/invite` | `user_ids` | nothing |
| `GET /groups/{id}/files` | nothing | list of `name`, `url`, `size` (bytes), `uploaded_by` |
| `GET /communities` | `scope` (`joined` or `find`) | Communities |
| `POST /communities` | `name`, `about`, `topic` (`institute`, `technology`, `city`) | Community, pending |
| `GET /communities/{id}` | nothing | Community |
| `PATCH /communities/{id}` | `about`, `cover_id` (`null` removes the cover) | Community. Only its owner and moderators |
| `PUT /communities/{id}/membership` | `joined` | Community |

## Chat

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /chats` | nothing | Chats, newest first |
| `POST /chats` | `user_ids`, `name` | Chat. One id opens or reuses the private chat, more make a group chat |
| `GET /chats/{id}` | nothing | Chat |
| `GET /chats/{id}/messages` | `after_id` or `before_id`, `since` | Messages, oldest first. `meta.seen_id` is the newest message someone else in the chat has read. `meta.now` comes back as `since`; together with `after_id` it adds `meta.changed`, older messages that were taken back or got a reaction |
| `POST /chats/{id}/messages` | `type`, `text`, `media_id`, `duration`, `reply_to_id` | Message |
| `DELETE /chats/{id}/messages/{messageId}` | nothing | Message with `unsent: true`. Only the sender. The file is deleted |
| `PUT /chats/{id}/messages/{messageId}/reaction` | `type` (`like`, `love`, `helpful`, `congrats`) or `null` | Message |
| `POST /chats/{id}/read` | nothing | nothing |
| `PUT /chats/{id}/mute` | `muted` | nothing |
| `POST /chats/{id}/people` | `user_ids` | nothing |
| `POST /chats/{id}/leave` | nothing | nothing |
| `GET /chats/{id}/people` | nothing | list of `user`, `role` |
| `GET /chats/{id}/media` | nothing | list of `type`, `id` (video), `url`, `thumb_url` |

An open chat asks for `after_id` every 4 seconds. When Laravel Reverb is ready, a socket event can call `_fetchNew()` in `lib/features/chat/chat_room.dart` instead of the timer. Let only members of a chat read it.

## Notifications

| Call | Sends | Returns in `data` |
|---|---|---|
| `GET /notifications` | `filter` (`all`, `unread`, `mentions`), `cursor` | Notifications, paged |
| `POST /notifications/read` | nothing | nothing. Marks all as read |
| `POST /notifications/{id}/read` | nothing | nothing |

## Photos, voice and video

| Call | Sends | Returns in `data` |
|---|---|---|
| `POST /media` | form data: `file`, `type` (`image`, `audio` or `document`). A `document` is a card photo for an admin and is always private | `id`, `type`, `url` |
| `POST /uploads` | `name`, `size` (bytes), `type: video` | `id`, `received: 0`. 422 over the limit from `/config` (1 GB unless an admin lowers it) |
| `GET /uploads/{id}` | nothing | `id`, `received` |
| `PUT /uploads/{id}` | `?offset=`, body is raw bytes (`application/octet-stream`, 4 MB at most) | `id`, `received` |
| `POST /uploads/{id}/finish` | `title`, `description`, `duration` | `id`, `type: video`, `url`, `thumb_url`, `duration` |

Videos arrive in 4 MB pieces, so PHP's `upload_max_filesize` can stay small. Add a piece only when `offset` equals what you already have, and always answer with the real `received`. After a lost connection the app asks `GET /uploads/{id}` and continues from there. Only the owner may send pieces. Keep ID card photos private and never return their address to other members.

## JSON shapes

### User

```json
{
  "id": 1,
  "name": "Tanvir Hasan",
  "role": "student",
  "technology": "Computer",
  "institute": "Dhaka Polytechnic Institute",
  "avatar_url": "https://cdn.example.com/tanvir.png",
  "cover_url": "https://cdn.example.com/campus.png",
  "semester": 5,
  "passing_year": null,
  "job_title": "",
  "company": "",
  "city": "Dhaka",
  "position": "",
  "verified": false,
  "open_to_mentoring": false,
  "open_to_work": true,
  "online": false,
  "headline": "Flutter learner, CST 5th semester. Looking for an internship in Dhaka.",
  "about": "Learning app development. Looking for an internship in Dhaka.",
  "skills": [
    "Flutter",
    "Laravel",
    "Networking"
  ],
  "connections_count": 128,
  "session": "2023-24",
  "work": [],
  "education": [
    {
      "title": "Dhaka Polytechnic Institute",
      "place": "Computer Technology",
      "period": "Session 2023-24"
    }
  ],
  "connection": "connected",
  "muted": false,
  "following": false
}
```

`semester` is only for students and `passing_year` only for alumni. `verified` means that an admin checked the alumni card or the teacher ID. `connection` is `self`, `none`, `sent`, `received` or `connected`. `GET /users/{id}` also returns `connection_path`: a list of Users between me and this member.

### Me

```json
{
  "...": "every User field, plus",
  "email": "tanvir.cst@example.com",
  "roll": "512847",
  "email_verified": true,
  "roll_verified": true,
  "review_status": "none",
  "review_reason": null,
  "celebration": {
    "type": "semester",
    "semester": 5
  },
  "next_semester_at": "2026-12-29T12:00:00Z"
}
```

`review_status`: `none`, `pending`, `approved`, `rejected`. `review_reason` is what the admin wrote for a refused card. `celebration` is `null`, or one of `{"type":"semester","semester":5}`, `{"type":"alumni"}`, `{"type":"alumni_verified"}`; the app shows the animation once and then calls `POST /me/celebration/seen`.

### Post

```json
{
  "id": 1,
  "kind": "normal",
  "title": "",
  "text": "আমাদের অফিসে ৪ জন ইলেকট্রিক্যাল ইন্টার্ন নিচ্ছি। শেষ সেমিস্টারের ছাত্রছাত্রীরা আমাকে মেসেজ দাও, আমি নিজে CV দেখে দিব।",
  "created_at": "2026-12-29T12:00:00Z",
  "author": {
    "id": 2,
    "name": "Nusrat Jahan",
    "role": "alumni",
    "...": "see User"
  },
  "media": [
    {
      "type": "image",
      "url": "https://cdn.example.com/solar.png"
    }
  ],
  "place": {
    "type": "community",
    "id": 1,
    "name": "Dhaka Polytechnic Institute"
  },
  "poll": null,
  "shared_post": null,
  "my_reaction": null,
  "reactions_count": 184,
  "comments_count": 46,
  "saved": true,
  "pinned": false,
  "status": "live",
  "category": "job",
  "edited": false,
  "can_manage": false,
  "event": null
}
```

`kind`: `normal`, `notice`, `event`. `my_reaction`: `null`, `like`, `love`, `helpful`, `congrats`. `place` is `null` or a group or community. `status`: `live`, or `waiting` until a group admin approves it. `category` is `null` outside communities. A notice or an event needs a teacher or someone who runs the community. `shared_post` is `null` or a Post. `event` is `null`, or for an event `at` (may be `null`), `place`, `going_count`, `interested_count`, `my_answer`. `can_manage` is true for who runs its group or community. `edited` is true after a change. A video inside `media` has all Video fields plus `"type":"video"`.

### Poll (`post.poll`)

```json
{
  "question": "When should we hold the extra practical class?",
  "ends_at": "2026-12-29T12:00:00Z",
  "options": [
    {
      "id": 1,
      "text": "Sunday, 10 AM",
      "votes": 21
    },
    {
      "id": 2,
      "text": "Tuesday, 2 PM",
      "votes": 13
    }
  ],
  "my_vote": null
}
```

`my_vote` is an option id or `null`.

### Comment

```json
{
  "id": 1,
  "parent_id": null,
  "text": "আপু, ৭ম সেমিস্টারের ইলেকট্রনিক্স থেকে আবেদন করা যাবে?",
  "created_at": "2026-12-29T12:00:00Z",
  "author": {
    "id": 2,
    "name": "Nusrat Jahan",
    "role": "alumni",
    "...": "see User"
  },
  "liked": true,
  "likes_count": 1
}
```

Send each reply right after its parent comment. `edited` is true after a change.

### Video

```json
{
  "id": 1,
  "post_id": 2,
  "title": "Taper turning on the lathe",
  "description": "Full class recording from the machine shop.",
  "thumb_url": "https://cdn.example.com/lab.png",
  "url": "",
  "duration": 760,
  "views_count": 4207,
  "created_at": "2026-12-29T12:00:00Z",
  "author": {
    "id": 2,
    "name": "Nusrat Jahan",
    "role": "alumni",
    "...": "see User"
  },
  "more": [
    "Video"
  ]
}
```

`more` (other videos by the same person) is only needed in `GET /videos/{id}`.

### Story list item

```json
{
  "user": {
    "id": 2,
    "name": "Nusrat Jahan",
    "role": "alumni",
    "...": "see User"
  },
  "stories": [
    {
      "id": 1,
      "by": 2,
      "text": "১০ বছর পর আবার ক্যাম্পাসে। চায়ের দোকানটা এখনো আছে!",
      "media_url": "https://cdn.example.com/story.png",
      "background": "black",
      "layout": {
        "media": { "x": 0.5, "y": 0.42, "scale": 1.6, "angle": 0 },
        "texts": [{ "text": "আবার ক্যাম্পাসে", "color": "#FFFFFF", "box": true, "x": 0.5, "y": 0.8, "scale": 1.2, "angle": -0.1 }]
      },
      "created_at": "2026-12-29T12:00:00Z",
      "seen": false,
      "liked": false
    },
    {
      "id": 2,
      "by": 2,
      "text": "Solar site e ajker kaj shesh.",
      "media_url": "https://cdn.example.com/solar.png",
      "created_at": "2026-12-29T12:00:00Z",
      "seen": false,
      "liked": false
    }
  ]
}
```

`layout` says where the member put things on a 9:16 page. `x` and `y` are the middle of the thing, from 0 to 1 of the page. At `scale` 1 a photo just fits inside the page and letters are 7.5% of the page width. `angle` is in radians. `null` for stories made before this existed.

One item per member, my own first. `background` (`blue`, `gold`, `teal`) is used when there is no media. `media_type`: `image` or `video`.

### Group

```json
{
  "id": 1,
  "name": "5th semester workshop",
  "about": "Practical classes, files and dates.",
  "cover_url": "https://cdn.example.com/lab.png",
  "privacy": "private",
  "members_count": 48,
  "new_posts_count": 6,
  "chat_id": 2,
  "approve_posts": true,
  "teachers_only": false,
  "membership": "member",
  "invite_url": "https://sutro.example.com/group/1"
}
```

`privacy`: `public`, `private`, `hidden`. `membership`: `none`, `asked`, `member`, `moderator`, `admin`.

### Community

```json
{
  "id": 1,
  "name": "Dhaka Polytechnic Institute",
  "about": "Students, teachers and alumni of the institute.",
  "cover_url": "https://cdn.example.com/campus.png",
  "members_count": 1640,
  "official": true,
  "joined": true,
  "status": "open",
  "can_manage": false,
  "can_post": true,
  "can_notice": false
}
```

`can_manage` is true for its owner and moderators. `status` is `open`, or `pending` until an admin approves it.

### Chat

```json
{
  "id": 1,
  "type": "direct",
  "title": "Nusrat Jahan",
  "people": [
    {
      "id": 2,
      "name": "Nusrat Jahan",
      "role": "alumni",
      "...": "see User"
    }
  ],
  "members_count": 2,
  "active_count": 0,
  "group_id": null,
  "unread_count": 2,
  "muted": false,
  "last_message": {
    "id": 7,
    "type": "text",
    "text": "CV ta PDF kore pathao",
    "created_at": "2026-12-29T12:00:00Z",
    "media_url": null,
    "thumb_url": null,
    "video_id": null,
    "duration": 0,
    "sender": {
      "id": 2,
      "name": "Nusrat Jahan",
      "role": "alumni",
      "...": "see User"
    },
    "seen": true
  }
}
```

`type`: `direct` or `group`. In a direct chat `people` holds the other person, in a group chat up to three faces.

### Message

```json
{
  "id": 1,
  "type": "text",
  "text": "Assalamu alaikum apu, internship post ta dekhlam. Ami CST theke, apply kora jabe?",
  "created_at": "2026-12-29T12:00:00Z",
  "media_url": null,
  "thumb_url": null,
  "video_id": null,
  "duration": 0,
  "sender": {
    "id": 2,
    "name": "Nusrat Jahan",
    "role": "alumni",
    "...": "see User"
  },
  "seen": true
}
```

`type`: `text`, `image`, `video`, `audio`. `duration` is in seconds. `reply_to` is `null` or `id`, `type`, `text`, `name` of the message it answers. `reactions` is a list of `type`, `count`; `my_reaction` is one type or `null`. `unsent` is true when the sender took it back; then only a short note is left in `text`.

### Notification

```json
{
  "id": 1,
  "to": 1,
  "type": "like",
  "actor": {
    "id": 2,
    "name": "Nusrat Jahan",
    "role": "alumni",
    "...": "see User"
  },
  "body": "and 12 others liked your post about the irrigation project",
  "created_at": "2026-12-29T12:00:00Z",
  "link": "/post/5"
}
```

`type`: `like`, `comment`, `mention`, `connection_request`, `connection_accepted`, `group_invite`, `group_request`, `group_post`, `share`, `semester`, `review`. `actor` is `null` for a message from the admins. `body` follows the actor's name, in the member's language. `link` is a path inside the app.
