# Bug reports: in-game Report a Bug, and a Discord server

Approved and built 2026-12-17: the window, the sender and pending queue, the relay and the Discord setup (`tools/bug_relay/README.md`). The relay is deployed and the server made by the developer.

## Why
Players need an easy way to tell us what broke, and we need reports we can act
on: version, where they were, what they were doing, and the log, without a
back-and-forth asking for each. The game stays fully playable offline; only
sending a report needs a connection, and a report written offline is kept and
sent later.

## Two parts

### 1. The Discord server (community, discussion, announcements)
Made by you (it needs your Discord account); this concept gives its layout and
text, ready to paste.

- **Channels**
  - INFO: `#welcome` (what the game is, the rules, how to report bugs),
    `#announcements` (releases, with the patch notes the launcher shows),
    `#roadmap`
  - GAME: `#general`, `#screenshots`, `#classes-and-builds`, `#suggestions`
  - BUGS: `#bug-reports` (a forum: the game makes a post for each report,
    titled with its issue number and category; players reply in it, you tag
    it New, Confirmed, Fixed...), `#bug-talk` (players discuss a bug, "is this intended?")
  - `#off-topic`
- **Roles**: Developer, Tester (early builds), Player. Only Developer posts in
  `#announcements`.
- **Rules** (short): be kind, no spoilers outside threads, report bugs with the
  in-game button where you can, no cheating tools or leaked builds.
- A webhook on `#bug-reports` for the relay (below), named "Bug Reports".

### 2. Report a Bug in the game
- **Where**: a Report a Bug button in the Esc menu (`ui/game_menu.gd`, between
  Options and Log Out), and on character select (`FrontEnd`) for bugs before
  entering the world. A key binding `report_bug` (unbound by default) in
  `Settings.ACTIONS`.
- **The window** (`ui/bug_report_window.gd`, `BugReportWindow`, Gothic gilt
  like every window, dragged by its title):
  - Category dropdown: Gameplay, Quests, Classes and Spells, Graphics,
    Performance, Interface, Crash or Freeze, Other.
  - Title (one line) and What happened? (a text box, with a hint: what you did,
    what you expected, what happened instead).
  - Tick boxes: Include a screenshot (on; taken from the moment before the
    window opened, shown as a thumbnail), Include the game log (on).
  - "What's sent" line under them, hover for the full list.
  - Buttons: Send, Copy Report (to the clipboard, for pasting into Discord
    yourself), Cancel.
  - After Send: "Report sent. Thank you!" with its number, or "No connection:
    your report is saved and will be sent next time you play."
- **What's attached** (shown to the player before sending; nothing personal):
  - game version and launcher profile's version, mods on (`Mods`)
  - OS, graphics card and driver, window size, the Video and Performance
    options
  - character: race, class, level, zone, position, continent, party size
  - the last 200 lines of the game's log (`user://logs/godot.log`), with the
    Windows user name in paths replaced by `<user>`
  - the screenshot (game view and HUD, as a PNG, scaled to at most 1280 wide)
  - not sent: the character's name, the save, the player's name or email,
    chat, IP (the relay doesn't log it)
- **Sending** (`scripts/report/bug_reports.gd`, `BugReports`, static, an
  `HTTPRequest` on a worker so the game never stalls): a JSON POST (screenshot
  as base64) to the relay's URL (`BugReports.RELAY_URL`, set at build time).
  Failed sends go to `<profile>/bug_reports/pending/<time>.json` and are tried
  again on the next start, quietly, up to a week old.
- **Rate limits**: at most one report a minute and 10 a day from the game;
  the relay limits too.
- **Developer runs** send nothing unless `--send-bug-reports` is passed (they
  show what would be sent), so testing never fills the channel.

### 3. The relay (a small Cloudflare Worker, free tier)
`tools/bug_relay/worker.js` with `wrangler.toml` and a README of the steps to
deploy it to your Cloudflare account. It holds the secrets, so they're never in
the game:
- takes the game's POST, checks its shape and size (8 MB at most), the game's
  version string and a simple per-IP rate limit (5 an hour), without storing
  the IP
- files a GitHub issue on `BountieHuntre/ai-rpg` (a fine-grained token with
  issues only) labelled `bug` and the category, the log in a collapsed block,
  the screenshot uploaded as a Discord attachment and linked
- posts to `#bug-reports` by its webhook: the title, category, version, zone,
  class and level, the issue's link, and the screenshot
- answers with the issue number, which the window shows
- Either half can be switched off (only Discord, or only GitHub).

## What's new and what's reused
- Reused: `UiStyle` for the window, `Settings` for the key binding, `Mods`
  and `config/version` for what's sent, `GameState.profile_dir` for pending
  reports, the HUD's existing screenshot path (`get_viewport().get_texture()`).
- New: `BugReportWindow`, `BugReports`, the relay, the Discord server.

## Files
`ui/game_menu.gd`, `scenes/front_end/front_end.gd`, `scripts/autoload/settings.gd`
(the action), new `ui/bug_report_window.gd`, `scripts/report/bug_reports.gd`,
`tools/bug_relay/`, `CLAUDE.md`, `docs/MODDING.md` (mods named in reports).
The privacy line goes in the launcher's first page and the README.

## Checks
- Offline (network off): the window saves the report, the game plays on, the
  next start sends it.
- Against a local copy of the relay (`wrangler dev`): a report makes an issue
  on a test repository and a post in a test channel, with screenshot and log;
  the rate limits refuse the 11th.
- The log scrub leaves no Windows user name; nothing personal in the JSON.
- Release build (`--pretend-release`): the button shows and sends; developer
  runs don't send.

## Needs from you
- Make the Discord server (layout above) and a webhook on `#bug-reports`.
- A Cloudflare account (free) to deploy the relay, and a GitHub fine-grained
  token for issues on the repository. You paste the secrets into Cloudflare;
  they never go into the game or the repository.

## Closing reports (added 2026-12-17)

Moderators close reports in Discord: `/close` (as Fixed, Not a Bug,
Duplicate or Can't Reproduce, with an optional note), `/reopen` and
`/confirm` in a report's post close, reopen or comment on its GitHub issue
and set the post's status tag, archiving a closed post. Closing or reopening
the issue on GitHub (or "Fixes #12" in a commit) does the same to the post.
Setup: `tools/bug_relay/README.md` step 4. Screenshots show the player's
characters' names as `***`.
