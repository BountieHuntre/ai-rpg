# Bug reports: the relay and the Discord server

The game's Report a Bug window (`ui/bug_report_window.gd`, sent by
`scripts/report/bug_reports.gd`) posts each report to this relay, a
Cloudflare Worker (`worker.js`), which files a GitHub issue and posts it with
its screenshot to the Discord server's `#bug-reports`. The relay holds the
GitHub token and the Discord webhook, so they never go into the game.
Concept: `docs/concepts/systems/bug_report.md`.

Until the relay's address is in the game (`BugReports.RELAY_URL`), reports
are saved in the player's profile (`bug_reports/pending/`) and sent once a
build has it.

## 1. The Discord server

Create a server (Discord: + > Create My Own > For a club or community), then:

**Categories and channels**
- INFO: `#welcome`, `#announcements`, `#roadmap`
- GAME: `#general`, `#screenshots`, `#classes-and-builds`, `#suggestions`
- BUGS: `#bug-reports` (a **forum** channel), `#bug-talk`
- `#off-topic`

**Roles**: Developer (you), Tester (players trying early builds), Player.

**Permissions**
- `#announcements`, `#roadmap`: everyone can read and add reactions, only
  Developer can send messages (Edit Channel > Permissions > @everyone: Send
  Messages off).
- `#bug-reports`: make it with Create Channel > **Forum**. Each report the
  game sends becomes a post of its own, titled "#12 [Quests] Wolf pelts stop
  dropping" (the GitHub issue's number first), so they can be searched,
  sorted and filtered by tag. Permissions for @everyone: Create Posts off
  (only the game posts), Send Messages in Posts on (players reply in a
  report's post with "me too" or more detail). Edit Channel > Overview:
  Default Layout List view, Sort by Recent activity, and a Post Guidelines
  line such as "Posts come from the game's Report a Bug window; reply to add
  what you saw."
- `#bug-reports`'s **tags** (Edit Channel > Tags): status tags for you to
  change by hand: New (the relay adds it), Confirmed, Fixed, Can't
  Reproduce, Duplicate, Not a Bug. Tick "Only allow moderators to apply
  tag" on the status ones. Mark a fixed report Fixed and close the post
  (it stays searchable). Category tags too if you like (Gameplay, Quests,
  Classes and Spells, Graphics, Performance, Interface, Crash or Freeze,
  Other), for filtering; see below for having the relay put them on.
- Server Settings > Community (optional) gives a rules screen and a
  welcome screen.

**The webhook**: `#bug-reports` > Edit Channel > Integrations > Webhooks >
New Webhook, name it "Bug Reports", Copy Webhook URL. Keep it secret: it's
step 3's `DISCORD_WEBHOOK`.

**Tagging posts by category (optional)**: each post's title already holds its
category ("[Quests]"), so the forum's search finds them by it without tags.
To have the relay also put the category's tag and New on each post, it needs
the tags' ids, which Discord's app doesn't show; any Discord bot you add to the
server can read them (the forum channel's `available_tags`). Put them in
`wrangler.toml`'s `DISCORD_TAGS`:

```
DISCORD_TAGS = '{"Gameplay": "1234...", "Quests": "...", "Classes and Spells": "...", "Graphics": "...", "Performance": "...", "Interface": "...", "Crash or Freeze": "...", "Other": "...", "New": "..."}'
```

Left as `{}`, posts come untagged and you tag them by hand.

**The server's id** (optional, to link each issue to its Discord post with
the screenshot): User Settings > Advanced > Developer Mode on, then
right-click the server > Copy Server ID, into `wrangler.toml`'s
`DISCORD_GUILD_ID`.

**#welcome text** (to paste):

> Welcome to AI RPG's server!
>
> **Found a bug?** In the game press Esc > Report a Bug (or use the button
> on character select). It sends what we need (version, where you were, the
> log and a screenshot) and lands in #bug-reports. Talk about bugs in
> #bug-talk, or in a report's thread.
>
> **Rules**
> 1. Be kind. No harassment, hate or slurs.
> 2. Keep spoilers in threads, marked as spoilers.
> 3. Report bugs with the in-game button where you can.
> 4. No cheats, exploits shared for abuse, or leaked builds.
> 5. Keep each channel to its topic; #off-topic for anything else.

## 2. A GitHub token

github.com > Settings > Developer settings > Personal access tokens >
Fine-grained tokens > Generate new token:
- Repository access: Only select repositories > `BountieHuntre/ai-rpg`
- Permissions > Repository > Issues: Read and write (nothing else)
- An expiry you'll remember to renew (a year at most).

Copy it: it's step 3's `GITHUB_TOKEN`.

## 3. Deploy the relay (Cloudflare, free)

Make a free Cloudflare account, install Node.js, then in this folder:

```
npx wrangler login
npx wrangler secret put GITHUB_TOKEN
npx wrangler secret put DISCORD_WEBHOOK
npx wrangler deploy
```

Paste each secret when asked. `deploy` prints the relay's address, such as
`https://ai-rpg-bug-relay.<you>.workers.dev`. Put it in
`scripts/report/bug_reports.gd`'s `RELAY_URL` and make a release.

Only one half wanted? Leave out that secret: without `GITHUB_TOKEN` reports
only go to Discord, without `DISCORD_WEBHOOK` only to GitHub.

## 4. Closing reports from Discord (optional)

Moderators can close a report from its forum post, and the relay closes its
GitHub issue to match:

- `/close` closes the post's issue on GitHub, sets the post's status tag and
  archives the post. Its `as` option says why: Fixed (if left out), Not a
  Bug, Duplicate or Can't Reproduce. Its `note` option adds a line, said in
  the post and as a comment on the issue.
- `/reopen` reopens the issue, tags the post Confirmed and unarchives it.
- `/confirm` tags the post Confirmed and notes it on the issue.

Only members who can manage threads see these commands. The forum's status
tags must be named as in step 1 (New, Confirmed, Fixed, Can't Reproduce,
Duplicate, Not a Bug); the post's category tag is kept.

A webhook can't change tags or archive posts, so this needs a small bot:

1. At <https://discord.com/developers/applications>, choose **New
   Application** and name it (Bug Reports). On its **General Information**
   page copy the **Application ID** and the **Public Key**.
2. On its **Bot** page choose **Reset Token** and copy the token. Leave
   Public Bot off.
3. Add the bot to your server by opening this address with your application
   id in it (View Channels, Read Message History, Manage Threads and Send
   Messages in Threads):
   `https://discord.com/oauth2/authorize?client_id=<application id>&scope=bot+applications.commands&permissions=292057842688`
4. Put the public key in `wrangler.toml`'s `DISCORD_PUBLIC_KEY`, then here:
   ```
   npx wrangler secret put DISCORD_BOT_TOKEN
   npx wrangler deploy
   ```
5. Back on the application's **General Information** page, set
   **Interactions Endpoint URL** to the relay's address with `/discord` on
   the end (`https://ai-rpg-bug-relay.<you>.workers.dev/discord`) and save.
   Discord checks it at once and refuses it if the relay isn't answering.
6. Register the commands on your server (once, and again if they change),
   with the token in the environment so it isn't saved anywhere:
   ```
   $env:DISCORD_BOT_TOKEN = "<the bot's token>"
   python register_commands.py <application id> <server id>
   ```

**And the other way:** closing or reopening an issue on GitHub, or a commit
saying "Fixes #12", can do the same to its post. In the repository's
**Settings > Webhooks > Add webhook**:

- the Payload URL is the relay's address with `/github` on the end;
- the Content type is `application/json`;
- the Secret is any long random text;
- under "Let me select individual events", tick only **Issues**.

Then run `npx wrangler secret put GITHUB_WEBHOOK_SECRET`, paste the same
text, and deploy again. A post already closed or open is left as it is, so
a change made from Discord isn't done twice. An issue closed on GitHub is
tagged Duplicate if it has the `duplicate` label, Not a Bug if it has
`invalid` or was closed as not planned, and Fixed otherwise.

## Testing

- Without Cloudflare: `python tools/bug_relay/test_relay.py <folder>` answers
  as the relay does and writes each report and screenshot into the folder;
  start the game with `-- --bug-relay=http://127.0.0.1:8787/`.
  `--fail` makes it refuse everything, to test reports kept for later.
- The relay's own code: `node <test script>` can call `worker.js`'s `fetch`
  directly with stand-ins for Discord and GitHub, as its commands were tested.
- The real relay on your machine: `npx wrangler dev`, with the secrets in a
  `.dev.vars` file here (never committed), pointing at a test repository
  and a test channel.
- Developer runs never send unless started with `--bug-relay=<url>` or
  `--send-bug-reports`; they write the report to
  `<profile>/bug_reports/dev/` and say where.

## Privacy

A report holds: the player's title and words, the category, the game's
version and mods, operating system, CPU, graphics card and driver, window
size and graphics options, the character's race, class, level, continent,
zone, position and party size, the log's last lines (with the Windows user
name, home folder and the character's name taken out) and, if ticked, a
screenshot (with the player's characters' names shown as `***`). Not the
character's name, the save, chat, or the player's
accounts. The relay keeps nothing: it uses the sender's address only as
its rate limiter's key, hashed.
