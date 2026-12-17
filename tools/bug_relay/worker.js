// The bug report relay: a Cloudflare Worker between the game and GitHub and
// Discord, so their secrets never go into the game. It takes the game's
// report (scripts/report/bug_reports.gd), checks it, files a GitHub issue,
// posts it with its screenshot to the Discord server's #bug-reports, and
// answers { number, url }. Setup: README.md beside this file.
//
// Settings (wrangler.toml [vars], secrets with `wrangler secret put`):
//   GITHUB_REPO      "owner/name" (a var)
//   GITHUB_TOKEN     fine-grained token, Issues read and write (a secret)
//   DISCORD_WEBHOOK  the #bug-reports forum's webhook URL (a secret)
//   DISCORD_GUILD_ID the server's id, to link each issue to its Discord post (optional var)
//   DISCORD_TAGS     the forum's tag ids by name, JSON: { "Quests": "1234...", "New": "5678..." }
//                    (optional var); each post gets its category's tag and "New"
// #bug-reports is a forum channel: each report is a post of its own, titled
// as the report, that players can reply in and the developer can tag
// (Fixed, Can't reproduce...) and close.
// Leave GITHUB_TOKEN or DISCORD_WEBHOOK out to use only the other.
//
// Closing reports from Discord (optional, README step 6): the relay is also
// the Discord app's Interactions Endpoint, at /discord. In a report's forum
// post a moderator runs /close (Fixed, Not a Bug, Duplicate, Can't
// Reproduce, with an optional note), /reopen or /confirm: the relay closes,
// reopens or comments on its GitHub issue, sets the post's status tag and
// archives a closed post. With a GitHub webhook at /github, closing or
// reopening the issue on GitHub (or by "Fixes #12" in a commit) does the same
// to the post.
//   DISCORD_PUBLIC_KEY    the Discord app's public key (a var)
//   DISCORD_BOT_TOKEN     its bot's token, to tag and archive posts (a secret)
//   GITHUB_WEBHOOK_SECRET the GitHub webhook's secret (a secret)

const MAX_BYTES = 8 * 1024 * 1024;
const CATEGORIES = ["Gameplay", "Quests", "Classes and Spells", "Graphics",
  "Performance", "Interface", "Crash or Freeze", "Other"];

export default {
  async fetch(request, env, ctx) {
    const path = new URL(request.url).pathname;
    if (path === "/discord") {
      return discordInteraction(request, env, ctx);
    }
    if (path === "/github") {
      return githubEvent(request, env);
    }
    if (request.method !== "POST") {
      return answer(405, { error: "POST only" });
    }
    if (request.headers.get("X-Game") !== "ai-rpg") {
      return answer(403, { error: "not from the game" });
    }
    const length = Number(request.headers.get("Content-Length") || 0);
    if (length > MAX_BYTES) {
      return answer(413, { error: "too big" });
    }
    // A few reports a minute from one address. The address is only the
    // limiter's key: it's never stored or sent on.
    if (env.LIMITER) {
      const ip = request.headers.get("CF-Connecting-IP") || "unknown";
      const { success } = await env.LIMITER.limit({ key: await hash(ip) });
      if (!success) {
        return answer(429, { error: "too many reports, try again later" });
      }
    }
    let report;
    try {
      const text = await request.text();
      if (text.length > MAX_BYTES) {
        return answer(413, { error: "too big" });
      }
      report = JSON.parse(text);
    } catch {
      return answer(400, { error: "not JSON" });
    }
    const problem = check(report);
    if (problem) {
      return answer(400, { error: problem });
    }
    let issue = null;
    if (env.GITHUB_TOKEN && env.GITHUB_REPO) {
      issue = await fileIssue(env, report);
      if (!issue) {
        return answer(502, { error: "GitHub refused the issue" });
      }
    }
    if (env.DISCORD_WEBHOOK) {
      const posted = await postDiscord(env, report, issue);
      if (posted && issue && env.DISCORD_GUILD_ID) {
        await linkDiscord(env, issue, posted);
      }
      if (!posted && !issue) {
        return answer(502, { error: "Discord refused the post" });
      }
    }
    return answer(200, { number: issue ? issue.number : 0, url: issue ? issue.html_url : "" });
  },
};

function answer(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

async function hash(text) {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// What's wrong with a report, or "" when nothing is.
function check(report) {
  if (typeof report !== "object" || report === null) return "no report";
  if (report.game !== "ai-rpg") return "not this game's";
  if (!CATEGORIES.includes(report.category)) return "unknown category";
  if (typeof report.title !== "string" || report.title.trim() === "" || report.title.length > 120) return "bad title";
  if (typeof report.text !== "string" || report.text.length > 8000) return "bad text";
  if (typeof report.details !== "object" || report.details === null) return "no details";
  if (typeof report.log !== "string" || typeof report.screenshot !== "string") return "bad log or screenshot";
  return "";
}

// Text from players can't ping anyone or break out of its block.
function quiet(text) {
  return String(text).replace(/@/g, "@​").replace(/```/g, "'''");
}

function detailLines(details) {
  const lines = [];
  for (const [key, value] of Object.entries(details)) {
    if (key === "options") continue;
    const shown = Array.isArray(value) ? (value.length ? value.join(", ") : "none") : value;
    lines.push(`| ${quiet(key)} | ${quiet(shown)} |`);
  }
  return lines;
}

async function fileIssue(env, report) {
  const details = report.details;
  const body = [
    quiet(report.text) || "_(no description)_",
    "",
    "| | |",
    "|---|---|",
    ...detailLines(details),
    "",
    "<details><summary>Graphics options</summary>",
    "",
    "```json",
    quiet(JSON.stringify(details.options || {}, null, 2)),
    "```",
    "</details>",
  ];
  if (report.log) {
    body.push("", "<details><summary>Game log (last lines)</summary>", "", "```", quiet(report.log).slice(-60000), "```", "</details>");
  }
  if (report.screenshot) {
    body.push("", "_Screenshot: in the Discord post._");
  }
  body.push("", "_Sent from the game's Report a Bug window._");
  const reply = await fetch(`https://api.github.com/repos/${env.GITHUB_REPO}/issues`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${env.GITHUB_TOKEN}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "ai-rpg-bug-relay",
    },
    body: JSON.stringify({
      title: `[${report.category}] ${quiet(report.title)}`,
      body: body.join("\n"),
      labels: ["bug"],
    }),
  });
  return reply.ok ? await reply.json() : null;
}

async function postDiscord(env, report, issue) {
  const d = report.details;
  const where = [d.zone, d.position].filter(Boolean).join(" at ");
  const embed = {
    title: `[${report.category}] ${quiet(report.title)}`.slice(0, 256),
    description: quiet(report.text).slice(0, 3500),
    color: 0xc9a227,
    fields: [
      { name: "Version", value: `${quiet(d.version || "?")} (${quiet(d.build || "?")})`, inline: true },
      { name: "Character", value: quiet([d.race, d.class, d.level ? `level ${d.level}` : ""].filter(Boolean).join(" ") || "character select"), inline: true },
      { name: "Where", value: quiet(where || "-"), inline: true },
    ],
  };
  if (issue) {
    embed.url = issue.html_url;
    embed.fields.push({ name: "Issue", value: `#${issue.number}`, inline: true });
  }
  const form = new FormData();
  const payload = { username: "Bug Reports", embeds: [embed], allowed_mentions: { parse: [] } };
  // A forum post of its own, titled as the report, with its tags.
  payload.thread_name = `${issue ? `#${issue.number} ` : ""}[${report.category}] ${report.title}`.slice(0, 100);
  const tags = forumTags(env, report.category);
  if (tags.length) payload.applied_tags = tags;
  if (report.screenshot) {
    embed.image = { url: "attachment://screenshot.png" };
    const bytes = Uint8Array.from(atob(report.screenshot), (c) => c.charCodeAt(0));
    form.append("files[0]", new Blob([bytes], { type: "image/png" }), "screenshot.png");
  }
  form.append("payload_json", JSON.stringify(payload));
  const reply = await fetch(`${env.DISCORD_WEBHOOK}?wait=true`, { method: "POST", body: form });
  return reply.ok ? await reply.json() : null;
}

// The forum tag ids for a report: its category's and "New" (DISCORD_TAGS).
function forumTags(env, category) {
  if (!env.DISCORD_TAGS) return [];
  let ids;
  try {
    ids = typeof env.DISCORD_TAGS === "string" ? JSON.parse(env.DISCORD_TAGS) : env.DISCORD_TAGS;
  } catch {
    return [];
  }
  return [ids[category], ids.New].filter(Boolean).slice(0, 5);
}

// Adds the Discord post's link (with the screenshot) to the issue.
async function linkDiscord(env, issue, message) {
  const link = `https://discord.com/channels/${env.DISCORD_GUILD_ID}/${message.channel_id}/${message.id}`;
  await fetch(issue.url, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${env.GITHUB_TOKEN}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "ai-rpg-bug-relay",
    },
    body: JSON.stringify({ body: issue.body.replace("_Screenshot: in the Discord post._", `_Screenshot: [in the Discord post](${link})._`) }),
  });
}


// --- Closing reports: Discord's commands and GitHub's events ---------------

// The forum's status tags, one at a time on a post; the rest are categories.
const STATUSES = ["New", "Confirmed", "Fixed", "Can't Reproduce", "Duplicate", "Not a Bug"];
const CLOSED_STATUSES = ["Fixed", "Can't Reproduce", "Duplicate", "Not a Bug"];
const MANAGE_THREADS = 1n << 34n;
const ADMINISTRATOR = 1n << 3n;

function sameName(a, b) {
  const plain = (text) => String(text).toLowerCase().replace(/[’']/g, "'").trim();
  return plain(a) === plain(b);
}

function hexBytes(hex) {
  return Uint8Array.from(hex.match(/../g) || [], (pair) => parseInt(pair, 16));
}

async function discordInteraction(request, env, ctx) {
  if (request.method !== "POST" || !env.DISCORD_PUBLIC_KEY) {
    return answer(404, { error: "not set up" });
  }
  const signature = request.headers.get("X-Signature-Ed25519") || "";
  const timestamp = request.headers.get("X-Signature-Timestamp") || "";
  const body = await request.text();
  let good = false;
  try {
    const key = await crypto.subtle.importKey("raw", hexBytes(env.DISCORD_PUBLIC_KEY), { name: "Ed25519" }, false, ["verify"]);
    good = await crypto.subtle.verify("Ed25519", key, hexBytes(signature), new TextEncoder().encode(timestamp + body));
  } catch {
    good = false;
  }
  if (!good) {
    return new Response("bad signature", { status: 401 });
  }
  const interaction = JSON.parse(body);
  if (interaction.type === 1) {
    return answer(200, { type: 1 });
  }
  if (interaction.type !== 2) {
    return answer(400, { error: "unknown interaction" });
  }
  const say = (text) => answer(200, { type: 4, data: { content: text, flags: 64, allowed_mentions: { parse: [] } } });
  const permissions = BigInt(interaction.member?.permissions || "0");
  if (!(permissions & MANAGE_THREADS) && !(permissions & ADMINISTRATOR)) {
    return say("Only moderators can do that.");
  }
  const channel = interaction.channel || {};
  const number = issueOfThread(channel.name);
  if (!number) {
    return say("Use this in a bug report's post.");
  }
  // Discord wants an answer within 3 seconds: say "thinking", then finish.
  ctx.waitUntil(runCommand(env, interaction, channel, number));
  return answer(200, { type: 5 });
}

// The issue number in a post's title, "#12 [Quests] ...".
function issueOfThread(name) {
  const found = /^#(\d+) /.exec(String(name || ""));
  return found ? Number(found[1]) : 0;
}

function option(interaction, name) {
  const found = (interaction.data.options || []).find((one) => one.name === name);
  return found ? String(found.value) : "";
}

async function runCommand(env, interaction, channel, number) {
  const who = interaction.member?.nick || interaction.member?.user?.global_name || interaction.member?.user?.username || "a moderator";
  const command = interaction.data.name;
  const note = option(interaction, "note");
  const said = note ? ` ${quiet(note)}` : "";
  const comment = (what) => github(env, `issues/${number}/comments`, "POST", { body: `${what} by ${quiet(who)} in Discord.${note ? `\n\n${quiet(note)}` : ""}` });
  try {
    // The post's tag changes first, so GitHub's echo of the change finds
    // nothing to do; a closed post is archived last, after the answer.
    if (command === "close") {
      const status = option(interaction, "as") || "Fixed";
      await setPost(env, channel, status, false);
      await comment(`Closed as **${status}**`);
      await github(env, `issues/${number}`, "PATCH", { state: "closed", state_reason: status === "Fixed" ? "completed" : "not_planned" });
      if (ISSUE_LABELS[status]) await github(env, `issues/${number}/labels`, "POST", { labels: [ISSUE_LABELS[status]] });
      await finish(env, interaction, `Closed as **${status}**.${said} (GitHub issue #${number} closed.)`);
      await setPost(env, { id: channel.id }, status, true);
    } else if (command === "reopen") {
      await setPost(env, channel, "Confirmed", false);
      await comment("Reopened");
      await github(env, `issues/${number}`, "PATCH", { state: "open" });
      for (const label of Object.values(ISSUE_LABELS)) {
        await github(env, `issues/${number}/labels/${encodeURIComponent(label)}`, "DELETE").catch(() => {});
      }
      await finish(env, interaction, `Reopened.${said} (GitHub issue #${number} reopened.)`);
    } else if (command === "confirm") {
      await setPost(env, channel, "Confirmed", false);
      await comment("Confirmed");
      await finish(env, interaction, `Confirmed.${said} (Noted on GitHub issue #${number}.)`);
    } else {
      await finish(env, interaction, "Unknown command.");
    }
  } catch (problem) {
    await finish(env, interaction, `That didn't work: ${quiet(problem.message || problem)}`);
  }
}

// GitHub's own default labels for why an issue was closed; GitHub's events
// read them back (githubEvent).
const ISSUE_LABELS = { "Duplicate": "duplicate", "Not a Bug": "invalid" };

// Fills in the "thinking" answer.
async function finish(env, interaction, text) {
  await fetch(`https://discord.com/api/v10/webhooks/${interaction.application_id}/${interaction.token}/messages/@original`, {
    method: "PATCH",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ content: text, allowed_mentions: { parse: [] } }),
  });
}

async function github(env, path, method, body) {
  const reply = await fetch(`https://api.github.com/repos/${env.GITHUB_REPO}/${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${env.GITHUB_TOKEN}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "ai-rpg-bug-relay",
    },
    body: JSON.stringify(body),
  });
  if (!reply.ok) {
    throw new Error(`GitHub said ${reply.status}`);
  }
  return reply.json();
}

async function discord(env, path, method, body) {
  const reply = await fetch(`https://discord.com/api/v10/${path}`, {
    method,
    headers: { Authorization: `Bot ${String(env.DISCORD_BOT_TOKEN).trim().replace(/^["']|["']$/g, "").replace(/^Bot /, "")}`, "Content-Type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  if (!reply.ok) {
    throw new Error(`Discord said ${reply.status}`);
  }
  return reply.status === 204 ? {} : reply.json();
}

// Gives a post its status tag (keeping its category's) and archives or
// unarchives it. Does nothing it needn't, so GitHub's echo of a change made
// from Discord changes nothing more.
async function setPost(env, channel, status, archived) {
  if (!env.DISCORD_BOT_TOKEN) return false;
  const thread = channel.parent_id && channel.applied_tags && channel.thread_metadata ? channel : await discord(env, `channels/${channel.id}`, "GET");
  const forum = await discord(env, `channels/${thread.parent_id}`, "GET");
  const tags = forum.available_tags || [];
  const statusIds = tags.filter((tag) => STATUSES.some((name) => sameName(name, tag.name))).map((tag) => tag.id);
  const wanted = tags.find((tag) => sameName(tag.name, status));
  const applied = (thread.applied_tags || []).filter((id) => !statusIds.includes(id));
  if (wanted) applied.unshift(wanted.id);
  const now = thread.thread_metadata?.archived === true;
  const sameTags = applied.length === (thread.applied_tags || []).length && applied.every((id) => thread.applied_tags.includes(id));
  if (sameTags && now === archived) return false;
  // An archived post must be unarchived before it can be changed.
  if (now) await discord(env, `channels/${thread.id}`, "PATCH", { archived: false });
  await discord(env, `channels/${thread.id}`, "PATCH", { applied_tags: applied.slice(0, 5) });
  if (archived) await discord(env, `channels/${thread.id}`, "PATCH", { archived: true });
  return true;
}

// GitHub's issue events: closing or reopening an issue there (or "Fixes #12"
// in a commit) tags its Discord post the same way, says so in it and
// archives or unarchives it. A post already closed or open is left alone,
// so changes made from Discord aren't done twice.
async function githubEvent(request, env) {
  if (request.method !== "POST" || !env.GITHUB_WEBHOOK_SECRET) {
    return answer(404, { error: "not set up" });
  }
  const body = await request.text();
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(env.GITHUB_WEBHOOK_SECRET), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signed = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body)));
  const expected = "sha256=" + [...signed].map((b) => b.toString(16).padStart(2, "0")).join("");
  const given = request.headers.get("X-Hub-Signature-256") || "";
  if (given.length !== expected.length || !timingSafeSame(given, expected)) {
    return new Response("bad signature", { status: 401 });
  }
  if (request.headers.get("X-GitHub-Event") !== "issues") {
    return answer(200, { ignored: true });
  }
  const event = JSON.parse(body);
  const found = /discord\.com\/channels\/\d+\/(\d+)/.exec(event.issue?.body || "");
  if (!found || !["closed", "reopened"].includes(event.action) || !env.DISCORD_BOT_TOKEN) {
    return answer(200, { ignored: true });
  }
  const closing = event.action === "closed";
  const names = (event.issue.labels || []).map((label) => label.name);
  let status = "Confirmed";
  if (closing) {
    status = "Fixed";
    if (names.some((name) => sameName(name, "duplicate"))) status = "Duplicate";
    else if (names.some((name) => sameName(name, "invalid")) || event.issue.state_reason === "not_planned") status = "Not a Bug";
  }
  try {
    const thread = await discord(env, `channels/${found[1]}`, "GET");
    const forum = await discord(env, `channels/${thread.parent_id}`, "GET");
    const current = (forum.available_tags || []).filter((tag) => (thread.applied_tags || []).includes(tag.id)).map((tag) => tag.name);
    const closedAlready = current.some((name) => CLOSED_STATUSES.some((one) => sameName(one, name)));
    if (closedAlready === closing) {
      return answer(200, { changed: false });
    }
    await setPost(env, thread, status, false);
    await discord(env, `channels/${thread.id}/messages`, "POST", { content: `${closing ? `Closed as **${status}**` : "Reopened"} on GitHub.`, allowed_mentions: { parse: [] } });
    if (closing) await setPost(env, thread, status, true);
    return answer(200, { changed: true });
  } catch (problem) {
    return answer(502, { error: String(problem.message || problem) });
  }
}

function timingSafeSame(a, b) {
  let difference = 0;
  for (let i = 0; i < a.length; i++) difference |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return difference === 0;
}
