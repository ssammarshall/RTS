"""PreToolUse hook on Bash and PowerShell: a commit message is one line in the form "Prefix: summary"
(see CLAUDE.md), and nothing in a commit or a pull request credits AI. Refuses the command with
the reason when a rule is broken."""
import json
import re
import shlex
import sys

ATTRIBUTION = re.compile(
    r"co-authored-by|generated with|noreply@anthropic|\U0001F916"
    r"|(?<![\w./-])(?:claude|anthropic|chatgpt|copilot)(?![\w./-])",
    re.IGNORECASE,
)
PREFIXES = ("Add", "Fix", "Change", "Refactor", "Update", "Docs")
PREFIXED = re.compile(r"(?:%s): \S" % "|".join(PREFIXES))
SEPARATORS = {"&&", "||", ";", "|"}


def deny(reason):
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": reason,
    }}))
    sys.exit(0)


def ask(reason):
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "ask",
        "permissionDecisionReason": reason,
    }}))
    sys.exit(0)


def commands(tokens):
    """Split a token list on shell separators into the separate commands."""
    current = []
    for token in tokens:
        if token in SEPARATORS:
            if current:
                yield current
            current = []
        else:
            current.append(token)
    if current:
        yield current


def option_values(args, names):
    values = []
    for i, arg in enumerate(args):
        for name in names:
            if arg == name and i + 1 < len(args):
                values.append(args[i + 1])
            elif name.startswith("--") and arg.startswith(name + "="):
                values.append(arg[len(name) + 1:])
            elif not name.startswith("--") and arg.startswith(name) and len(arg) > len(name):
                values.append(arg[len(name):])
    return values


def check_commit(args):
    if any(a in ("-F", "--file") or a.startswith("--file=") for a in args):
        ask("This commit reads its message from a file, so it can't be checked for one line "
            "and no AI credit. Use -m with a one-line message.")
    messages = option_values(args, ["-m", "--message"])
    if not messages:
        if "--no-edit" in args:
            return
        deny("Pass the commit message with -m: one line, no description.")
    if len(messages) > 1 or any("\n" in m.strip() for m in messages):
        deny("A commit message is one line with no description.")
    if any(ATTRIBUTION.search(m) for m in messages):
        deny("Nothing in a commit credits AI. Remove the attribution and try again.")
    if not PREFIXED.match(messages[0].strip()):
        deny("Start the commit message with one of " + ", ".join(p + ":" for p in PREFIXES)
             + " and a space, as in \"Fix: ended haulers leave the board's queue\" (see CLAUDE.md).")


def check_pull_request(args):
    if any(a in ("-F", "--body-file") or a.startswith("--body-file=") for a in args):
        ask("This pull request reads its body from a file, so it can't be checked for AI credit.")
    texts = option_values(args, ["-t", "--title", "-b", "--body"])
    if any(ATTRIBUTION.search(t) for t in texts):
        deny("Nothing in a pull request credits AI. Remove the attribution and try again.")


call = json.load(sys.stdin)
command = (call.get("tool_input") or {}).get("command") or ""
if not re.search(r"\bgit\b.*\bcommit\b|\bgh\s+pr\s+(create|edit)\b", command, re.S):
    sys.exit(0)
try:
    tokens = shlex.split(command, posix=True)
except ValueError:
    ask("This command couldn't be parsed to check its commit message or pull request text.")

for cmd in commands(tokens):
    if len(cmd) >= 2 and cmd[0] == "git":
        rest = [a for a in cmd[1:]]
        while rest and rest[0].startswith("-"):
            rest = rest[2:] if rest[0] in ("-C", "-c") else rest[1:]
        if rest and rest[0] == "commit":
            check_commit(rest[1:])
    if len(cmd) >= 3 and cmd[0] == "gh" and cmd[1] == "pr" and cmd[2] in ("create", "edit"):
        check_pull_request(cmd[3:])
