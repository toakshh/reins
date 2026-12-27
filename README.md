# Reins

Reins runs your AI agents for you, on your own Windows, Mac or Linux computer.
You talk to one head agent.
It plans the work, picks an agent or app for each part, runs parts at the same time, checks the results, and asks you before anything risky.
You can watch every agent and sub-agent live, in the terminal or as a graph in a window, and read back later what each one did.

![The Reins window: the conversation on the left, every agent at work on the right](images/window.png)

## Install

Nothing else has to be installed first, and no administrator rights are needed.

**Windows** 10 (version 1809) or 11, 64-bit. Open PowerShell and run:

```powershell
irm https://raw.githubusercontent.com/toakshh/reins/main/install.ps1 | iex
```

**Mac** with macOS 13.5 or newer, Apple silicon or Intel. Open Terminal and run:

```sh
curl -fsSL https://raw.githubusercontent.com/toakshh/reins/main/install.sh | sh
```

**Linux** with glibc, such as Ubuntu, Debian, Fedora or Arch, on a 64-bit Intel, AMD or ARM processor. Open a terminal and run:

```sh
curl -fsSL https://raw.githubusercontent.com/toakshh/reins/main/install.sh | sh
```

Then start it:

```sh
reins
```

Or open the window, which is also in the Start menu, in the Applications folder of your home, or in the menu of your apps:

```sh
reins gui
```

The download is about 40 to 60 MB.
If it breaks off, run the same command again and it goes on where it stopped.
You can read [install.ps1](install.ps1) or [install.sh](install.sh) before you run it.

| System | Where Reins goes | Good to know |
| --- | --- | --- |
| Windows | `%LOCALAPPDATA%\Programs\Reins` | The programs are not signed with a certificate yet. If Smart App Control is switched on, Windows may refuse to start them |
| Mac | `~/Library/Application Support/Reins`, and `Reins.app` in `~/Applications` | The app is not notarized by Apple. Installed with the command above it starts normally. After an update, macOS may ask for its permissions again |
| Linux | `~/.local/share/reins`, and the command in `~/.local/bin` | The window needs WebKitGTK 4.1, which many desktops already have. Without it, `reins gui` uses your browser, and the installer tells you what to install |

## Connect your agents

Reins does the planning and checking. The thinking is done by the AI apps you already have.
You need at least one of these, and each keeps its own sign-in.
Reins never asks for the password of any of them.

| App | How to connect it |
| --- | --- |
| Claude app | Type `/connect claude`, or press Connect in the Connect tab |
| Codex | Install the Codex app or command line and sign in there. Reins finds it by itself |
| Antigravity | Install the Antigravity app and sign in there. Reins finds it by itself |
| Antigravity IDE | Install it. Reins opens it on the project with the instructions ready, and you press send. Used only when you ask for it |
| Claude with an API key | Set the `ANTHROPIC_API_KEY` variable. This needs the Claude app or Claude Code on the computer too |
| A local model | Start the LM Studio server with a model loaded. This needs the Claude app or Claude Code on the computer too |

`reins doctor` shows what can be used right now, and how to fix what cannot.

### How the Claude app works for Reins

Reins gives its work to the Claude app itself.
It does not use, read or copy your Claude sign-in.

1. `/connect claude` adds a small Reins plugin to your Claude app and opens a new session there, with a message filled in.
2. Press Send once.
3. From then on that session takes jobs from Reins, one after the other. Reins looks at every step before it happens, with the permission level you chose in Reins.

Leave the session open while you want Claude to work for Reins.
When no session is open and there is work for Claude, Reins opens one and asks you to press Send.
If you would rather not, choose "Go on without the Claude app", and another agent does it.
The work uses your Claude plan and the model chosen in that session.
`/connect claude off` removes the plugin again.

## Connect your phone

Type `/connect phone` at any time, or open the Connect tab in the window.

1. **Notifications (ntfy).** Your phone buzzes when something is finished or needs a yes, with buttons to allow or deny. No account is needed. Messages pass through ntfy.sh, a public relay, under a long random name. For risky things there is only a Deny button, unless you choose otherwise.
2. **Telegram.** The same, and you can also talk to the head agent from anywhere. You create your own bot, and only your chat can use it.
3. **Dashboard over Wi-Fi.** The full dashboard in the phone's browser on the same network. Scan the code that is shown. The connection is not encrypted, so use it only on a network you trust.

For the third, the firewall of your computer may ask whether to allow `node` on private networks.
Without that, the phone cannot reach the computer.
Notifications are held back while you are active in the terminal or window.
`/connect phone off` ends all of it.

## Use it

```sh
reins
```

![The terminal: three agents at work, each a coloured line that ends where you type](images/terminal.png)

Every agent is a rein.
It leaves the line of whoever started it, runs down beside the conversation while the agent works, and joins back when the work is done.
All reins that are still out end in your hand: the line at the bottom, where you type.
Just above it, each agent at work has a row with its number, what it is doing right now and how busy it is.

- Click an agent, or press Tab, to open it: what it does, and what it was given. Alt+3 opens agent 3.
- Esc or F2 goes back to the conversation. F3 or `/board` is the board: who worked when, and how busily. F4 or `/log` is the log.
- A question comes as a bright slip above the line you type in, red when it needs special care. Click an answer, press its number, or write your own.
- `/` shows every command.

`reins --plain` is the same conversation as simple lines of text, for windows that cannot draw or for a screen reader.

Say what you want in your own words, for example "build a habit tracker with a nice interface and a small API".
New work goes into the `Reins` folder in your user folder, unless you name another one or change it with `/folder`.

| Command | What it does |
| --- | --- |
| `reins` | Talk to the head agent and watch every agent |
| `reins "fix the failing tests in my shop project"` | One request, then exit when it is finished |
| `reins gui` | Open the window with the live graph. Add `--browser` to use your browser instead |
| `reins connect` | What is connected. `reins connect phone` and `reins connect claude` set it up |
| `reins status` | Tasks and spending |
| `reins log A3 -f` | What agent A3 did, step by step, and follow it live |
| `reins log check` | Prove that nothing in the log was changed or removed |
| `reins memory` | What it remembers |
| `reins skills` | The skills it has |
| `reins mode auto` | Change how much it may do without asking |
| `reins rules` | See and change what is always allowed, asked or refused |
| `reins undo T3` | Put back the files task T3 changed |
| `reins improve` | Have the critic suggest upgrades from recent work |
| `reins update` | Get the newest version |
| `reins uninstall` | Remove Reins |
| `reins stop` | Stop the harness and everything it runs |

Inside the chat, `/help` lists the same shortcuts.
Work continues in the background when you close the terminal.
You can keep talking while a question is open: a longer line goes to the head agent, and the question keeps waiting.

## Watch it work

`reins gui` opens on the live view.

- Every agent is a strip on a line that leads back to the agent that started it.
- When an agent is started, its strip leaves from the one that sent it. Every step sends a signal back along the line, and a question to you travels all the way up in amber.
- Point at an agent to see its state, model, time, cost and last steps.
- Click it for the full picture: the exact instructions, tools and limits it was given, and everything it has done.
- Below the graph is the line of time: who ran when, who waited, and every single step. Drag it to see the graph as it was at that moment, or press Replay.

The other views are the tasks, the log, what Reins remembers and can do, and its connections.
On a phone the same graph is an outline.

## Memory

Tell it to remember something, in the conversation or with a command.

| You say | It holds |
| --- | --- |
| "Remember that I like short answers" or `/remember ...` | Everywhere, for good |
| "Remember for this project that we use pnpm" or `/remember here ...` | Only in that project folder. It fades once nothing has happened in the project for 60 days |
| "Remember for a week that the test server is down" | That long |

Every agent gets what applies to its folder.
`/memory` lists everything, and `/forget 3` deletes one.

## Skills

A skill is a manual that agents read before a certain kind of work.

```text
make a skill for careful security checks of web apps I own
```

1. One agent writes it.
2. Another agent tries it on a made-up case.
3. The strongest model examines the text and the attempt, gives points, and says what is missing. That is Claude Opus 5.6 when it can be reached.
4. This repeats up to three times. The best version is kept, and one that the examiner calls unsafe or weak is never installed.

If Opus 5.6 cannot be reached, the strongest model at hand examines the skill, and Reins tells you which one that was.
Opus gets a second look at it as soon as it is back.

Reins notes how work goes when a skill is used.
Trouble becomes a lesson, and from lessons it writes a better version, which is examined the same way.
`/skill undo <name>` brings back the version before.
Skills are plain files in the `skills` folder of `.reins`.
To choose another examiner or stop improvements, change `skills` in `config.json`.

## The log

Everything is written down: what each agent was given, every step, every question and your answer, every change of a file, and every cost.
`/log` shows it, `/log A3` or `/log T3` only one agent or task, and `/log words` searches.

No agent and no command of Reins can change or remove an entry, and the database itself refuses it.
Each entry also carries a seal that depends on all entries before it.
`/log check` works through all of them and tells you if anything was altered.

## Permission levels

| Mode | Without asking, it may |
| --- | --- |
| `plan` | Look, and change nothing |
| `ask` | Read. It asks before every change, command or app. This is where it starts |
| `edits` | Also edit files inside the project folder |
| `auto` | Also run ordinary commands and use apps. It asks for risky things |
| `full` | Do everything except what would wreck the computer |

Risky means things like deleting, pushing, publishing, installing system-wide, sending, buying, touching files that hold secrets, or changing anything outside the project folder.
`full` can only be turned on by someone at the computer.
The system itself asks: Windows with Windows Hello if you have set it up and a plain question if not, a Mac with Touch ID or your password, and Linux with a question and your password.
It ends when the harness restarts.
No answer counts as no.

Agents cannot change their own permissions, and cannot edit the files that enforce them.
Password managers, sign-in and administrator prompts of the system, and the Claude app are off limits in every mode.

Your own rules come on top, for example:

| Rule | Effect |
| --- | --- |
| `/rules deny command(npm publish*)` | Never publish |
| `/rules ask browser(https://bank.example/*)` | Always ask on that site |
| `/rules allow command(npm test)` | Never ask about this command |

A phone can make the rules stricter but not looser, except for taking back something that was always allowed.
In the dashboard, open the mode menu and choose "Rules and decisions" to see your rules and what was allowed or refused lately.

## How work is divided

The head agent splits a request into tasks and says which kind of work each one is.
Reins then picks the cheapest model that is good enough for that kind and difficulty, and prefers the agent you chose for it.
By default architecture and backend go to Claude, and interface work goes to Antigravity.
It learns from results: a model that keeps failing at something is picked less often for it.

Tasks that touch different folders run at the same time.
Tasks that would touch the same files wait for each other.
An agent can start helpers of its own for parts of its task, and those can start helpers too. It ends there, so that work does not get lost in layers.
A helper never gets more access, more folders or more money than the agent that asked for it.

Before a task counts as done:

1. The commands you or the head agent named as checks must pass.
2. A critic, on a different model where possible, reads the changes.
3. If either finds a problem, the task goes back to be fixed, twice at most.

If an agent fails, runs out of quota or gets stuck repeating itself, the head agent hears why and decides what to do next.
It may retry a task twice by itself, and after that it has to ask you.
If no agent can be reached at all, your messages wait and are tried again by themselves, at growing intervals of up to an hour.

## Spending

There is a daily limit, 10 dollars to begin with.
Change it with `/budget 5`.
As you get near it, cheaper models are picked.
At the limit, work pauses and you are asked.
"Stop for today" holds until midnight, or until you raise the limit.
The Claude app, Codex and Antigravity use your plan instead of dollars, and Reins moves work elsewhere when a plan runs out.

## Undo

Reins takes a snapshot of the project folder before and after each task, kept apart from your own git history.
`reins undo T3` puts back the files that T3's agent reported changing.
Files that changed in the same time without anyone claiming them are named and left alone, because they may be your own work.
`reins undo T3 all` puts those back too.
Files that were changed again after T3 are left alone, and you are told which.
What an undo replaces is kept in Reins' own trash.

Undo does not cover:

- `.env` and other files that usually hold secrets, because they are never copied into a snapshot.
- Large or generated files: logs, databases, archives, videos, and folders like `node_modules`.
- Anything outside the project folder.
- Things like sent messages or installed programs.

## Browser and apps

Browser tasks run in a separate Chrome window that belongs to Reins, so your own tabs are left alone.
Sign in there once and it stays signed in.
To let it use your everyday Chrome, set `browser.mode` to `extension` in `config.json` and install the Playwright extension.

What a button really says on the page decides whether you are asked, not what the agent calls it.

For other apps, Reins reads the controls of a window and works with them directly.

| System | What app control needs |
| --- | --- |
| Windows | Nothing |
| Mac | Your permission once, in System Settings, Privacy & Security, Accessibility. Pictures of a window need Screen & System Audio Recording as well. Reins tells you when it is time |
| Linux | `python3-gi` and `gir1.2-atspi-2.0`, which most GNOME desktops already have. Under Wayland, no program may press keys or bring windows to the front for another, so there Reins can read, click and fill in fields, but not more |

Reins starts no new agents when memory or processor time is short, and queues the work instead.

## The critic

`reins improve` has a critic study recent runs: failures, retries, refusals and cost.
It proposes lessons and settings, and nothing is applied until you say yes to each one.
`/improve undo` takes back the last one.

## Settings

Everything is in `.reins` in your user folder: `config.json`, the history, snapshots and the log `daemon.log`.
You can edit `config.json` while Reins runs, and it tells you which settings changed.
Set the `REINS_HOME` variable to use a different folder.

## Your data

Reins runs on your computer and has no server of its own.
It sends nothing to its maker, and it looks for updates only when you run `reins update`.
What you ask goes to the AI apps you connected, under their terms.
Phone messages go through the service you chose for them.

## Update and remove

```sh
reins update
```

```sh
reins uninstall
```

Removing Reins leaves your settings, memory, skills and log in `.reins`.
`reins uninstall --everything` deletes those too.

## Limits worth knowing

- Antigravity is stopped before every step by a hook in a folder that belongs to Reins, so your permission mode applies to it too. If a step ever runs without having asked, Reins ends that run. Your own Antigravity settings and plugins are not touched, and its plugins are not used.
- The Claude app asks Reins before every step while it works on a job. Between jobs, the session follows the app's own rules. If hooks are switched off in the app, Reins notices and gives it no work.
- The Antigravity IDE is different. Reins only opens it, and what happens in there is between you and it.
- The log cannot be altered through Reins. A program that runs with your rights could still damage the file itself. It cannot do that unseen: `/log check` finds it.
- A skill that was examined can still be wrong. The examiner reads and tries it, but a real job can bring something new.
- Permission checks read each command before it runs. They catch what is written in the command, not what a script does once started. A script runs with your own rights. Use `ask` mode for anything you do not trust.
- Tasks that run at the same time share one project folder. Each may only edit its own part, but a build or test in one can see half-finished files of another.
- App control needs apps that describe their controls to the system. Games and some custom interfaces do not.

## What is inside

Reins contains Node.js and other free software. The licences are in `THIRD-PARTY-NOTICES.txt`, `NATIVE-NOTICES.txt` and `runtime/LICENSE` in the installed version.
The installer fetches the Claude Agent SDK straight from Anthropic's package on npm, and its own terms apply to it.
Reins is not made or endorsed by Anthropic, OpenAI or Google.

You may download Reins and use it for free.
No open source licence has been chosen yet, so the rights to its own code stay with its author.

Found a problem? Open an issue here, and leave out anything private from your log.
