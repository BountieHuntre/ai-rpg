"""Registers the bug report forum's commands (/close, /reopen, /confirm) with
the Discord app, on one server, where they show at once. Run it once, and
again after changing them here:

    $env:DISCORD_BOT_TOKEN = "<the bot's token>"
    python register_commands.py <application id> <server id>

The token is read from the environment so it never lands in a file or the
shell's history. Only members who can manage threads see the commands.
"""

import json
import os
import sys
import urllib.error
import urllib.request

MANAGE_THREADS = 1 << 34
NOTE = {"type": 3, "name": "note", "description": "A line to add, said in the post and on GitHub", "max_length": 500}
STATUSES = ["Fixed", "Not a Bug", "Duplicate", "Can't Reproduce"]

COMMANDS = [
	{
		"name": "close",
		"description": "Close this bug report and its GitHub issue",
		"options": [
			{"type": 3, "name": "as", "description": "Why it's closed (Fixed if left out)",
				"choices": [{"name": one, "value": one} for one in STATUSES]},
			NOTE,
		],
	},
	{"name": "reopen", "description": "Reopen this bug report and its GitHub issue", "options": [NOTE]},
	{"name": "confirm", "description": "Mark this bug report confirmed", "options": [NOTE]},
]


def main() -> None:
	if len(sys.argv) != 3:
		sys.exit(__doc__)
	token = os.environ.get("DISCORD_BOT_TOKEN", "")
	if not token:
		sys.exit('Set DISCORD_BOT_TOKEN first: $env:DISCORD_BOT_TOKEN = "<the bot\'s token>"')
	app, guild = sys.argv[1], sys.argv[2]
	for command in COMMANDS:
		command["default_member_permissions"] = str(MANAGE_THREADS)
		command["contexts"] = [0]
	request = urllib.request.Request(
		f"https://discord.com/api/v10/applications/{app}/guilds/{guild}/commands",
		data=json.dumps(COMMANDS).encode(), method="PUT",
		headers={"Authorization": f"Bot {token}", "Content-Type": "application/json",
			"User-Agent": "DiscordBot (https://github.com/BountieHuntre/ai-rpg, 1)"})
	try:
		with urllib.request.urlopen(request, timeout=30) as reply:
			names = [one["name"] for one in json.load(reply)]
	except urllib.error.HTTPError as problem:
		sys.exit(f"Discord said {problem.code}: {problem.read().decode(errors='replace')}")
	print("Registered: /" + ", /".join(names))


if __name__ == "__main__":
	main()
