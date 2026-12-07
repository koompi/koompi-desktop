# The assistant

## Where it is

`Super+A` opens the assistant in a window in the middle of the screen.
The desktop dims behind it.
`Super+A`, `Escape` or a click outside the window puts it away.

`Super+O` asks a quick question in a line under the strip, without leaving your work.

Type a question and press Enter.
A new conversation offers three questions to start with; click one to ask it.
The conversation you were in reopens the next time you log in.
Its title is at the top of the window; "New chat" next to it starts another.

The icons down the left side are the assistant's other pages.
Point at one for its name; the top one spells them all out.

## Without the mouse

`Tab` goes round the whole window: from the box where you type to the send arrow, the paperclip, the model's name, the conversation, the icons down the left, "New chat", the close button, and back to the box.
Shift with `Tab` goes round the other way.
The conversation is one stop: the message you are on gets a ring, `Up` and `Down` move to the message above or below, and `Tab` goes on to that message's own buttons, such as Copy on a block of code.
`Enter` or `Space` presses whatever has the ring.
In the box, `Enter` sends and Shift with `Enter` starts a new line.
`Escape` in the conversation goes back to the box; anywhere else it puts the window away.
`F1` in the box lists every key.

## Reading an answer

The model that answers is named once, in the box where you type, next to the paperclip.
A laptop before the name means it runs on this computer, a cloud that it runs somewhere else; "Using ChatGPT plan" after it means your ChatGPT sign-in pays for it.
A red dot comes first only when the model cannot answer.
Click the name to pick another model.
When the agent or another model wrote an answer, the exchange says so once, above its first message.
Scrolled up, a round arrow above the box takes you back to the newest message.

A strip appears at the top only when something needs doing: the model cannot be reached, needs a key, needs you to sign in, or has stopped answering.
It carries the button that fixes it, and it goes when nothing needs doing.

What the assistant did along the way is one line each, such as "Saved your name: Rithy".
When the answer already says what it did, such as asking the agent or running a command, the line just says "Details".
To see the exact call it made, click the line, or reach it with `Tab` and press `Space` or `Enter`; do it again to hide the call.

"Nothing backed this answer" marks an answer for which it looked something up, on the web, on a page, with the agent or in the browser, and found nothing it could score.
An answer whose sources carry a score says how well they back it instead, such as "Grounding 80% - traced", and a plain reply such as a greeting carries no mark.

## Slash commands

Anything starting with `/` is an instruction to the assistant itself, not a question for it.

| Command | Does |
| --- | --- |
| `/help` | list all of them |
| `/model` | show or change which model answers |
| `/key` | store the key a model needs |
| `/clear` | start a fresh conversation |
| `/save` and `/load` | keep a conversation and bring it back |
| `/attach` | send it a file |
| `/remember` and `/forget` | keep something across conversations, or drop it |
| `/memories` | see what it has kept |

Most models want an API key before they will answer.
The assistant tells you which one it needs and where to get it, and `/key` is where you put it.

## What it remembers

The assistant keeps notes across conversations and pulls in the relevant ones before it answers.
`/memories` lists them.
`/forget` removes one.

Turn the whole thing off in Settings under AI if you would rather it kept nothing.

## Talking instead of typing

Dictation needs the `koompi-kiri` package and a voice model on disk.
Kiri itself lives at github.com/koompiai/kiri; `koompi-kiri` builds it from there, and the installer does that for you.
The models are hundreds of megabytes, so nothing is downloaded until you ask:

```sh
kiri model download silero-vad     # required by every backend
kiri model download parakeet       # English
```

Then the AI key on the keyboard, or `Super+Shift+K` for Khmer, starts listening.
A red microphone appears in the top strip while it is.
`Super+Escape` cancels.

## The translator

The translator is in the island, the page after Ask.
`Super+O` opens the island on Ask's field; press `Tab` in it for the translator, and `Tab` again goes back.
With the island open, `Ctrl+5` goes straight to it.
Type, then press Enter; nothing is sent while you type.
It is online: the text goes to the engine the island names under the panes, Google unless `language.translator.engine` in your config says otherwise.
The two languages above the panes are the ones it uses; click one to change it.

## Agents in a terminal

```sh
koompi workbench
```

opens a persistent workspace for the coding agents, in a terminal, in your projects folder.
It needs Herdr installed; `./setup install --only-apps` puts it there.
