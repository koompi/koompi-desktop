pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * The to-do list, as the shell shows it. `koompi-todo` (shell-services/todo) owns todo.json: it reads a typed line for
 * its date, time, priority and repeat, keeps the order, and its daemon sends the reminders, so they fire with the
 * shell down. The shell keeps one `koompi-todo serve` and asks it for everything; the file is watched, so a task
 * added from the terminal or by the assistant shows at once.
 *
 * With no koompi-todo installed (a package install before roadmap phase 2) the list still works as a plain one: the
 * file is read and written here, and nothing is read from the words.
 */
Singleton {
    id: root

    property var filePath: Directories.todoPath
    // KOOMPI_TODO_BIN names a test's or a dev build's binary; otherwise the one setup installs
    readonly property string binary: {
        const override = Quickshell.env("KOOMPI_TODO_BIN");
        return override && override.length > 0 ? override : Quickshell.env("HOME") + "/.local/bin/koompi-todo";
    }
    // {id, content, done, due, priority, repeat, section, line}, in the order shown, done ones too
    property var list: []
    // koompi-todo answers; false is the plain list
    readonly property bool smart: server.running && root.ready
    property bool ready: false
    property int _tag: 0
    property var _waiting: ({})
    // serve stops one after another: wait longer each time, up to a minute
    property int _failures: 0
    // the day the sections were last worked out for; past midnight they are worked out again
    property string _day: Qt.formatDate(new Date(), "yyyy-MM-dd")

    // `done(ok, out, error)`: every request is answered, also when serve goes before it answers
    function request(op: string, args: var, done: var): void {
        if (!server.running) {
            done?.(false, null, "koompi-todo is not running");
            return;
        }
        const tag = ++root._tag;
        if (done)
            root._waiting[tag] = done;
        server.write(JSON.stringify({
            "op": op,
            "args": args.map(a => String(a)),
            "tag": tag
        }) + "\n");
    }

    // ask again after a change; the file watch also asks, for changes made elsewhere
    function change(op: string, args: var, done: var): void {
        root.request(op, args, (ok, out, error) => {
            done?.(ok, out, error);
            root.refresh();
        });
    }

    function refresh(): void {
        root._day = Qt.formatDate(new Date(), "yyyy-MM-dd");
        if (server.running)
            root.request("list", ["--all"], (ok, out) => {
                if (ok) {
                    root.list = out.tasks;
                    root.ready = true;
                    root._failures = 0;
                }
            });
        else
            todoFileView.reload();
    }

    // what a line would add, for the field's preview: {title, due, priority, repeat}
    function parse(line: string, done: var): void {
        root.request("parse", [line], (ok, out) => done(ok ? out : null));
    }

    function addTask(line: string): void {
        if (line.trim().length === 0)
            return;
        if (root.smart)
            root.change("add", [line], null);
        else
            root._plain(l => l.push({
                        "content": line,
                        "done": false
                    }));
    }

    function update(id: string, line: string): void {
        root.change("edit", [id, line], null);
    }

    function markDone(id: string): void {
        if (root.smart)
            root.change("done", [id], null);
        else
            root._plain(l => l[Number(id)].done = true);
    }

    function markUnfinished(id: string): void {
        if (root.smart)
            root.change("undone", [id], null);
        else
            root._plain(l => l[Number(id)].done = false);
    }

    function postpone(id: string): void {
        root.change("postpone", [id], null);
    }

    function setPriority(id: string, priority: int): void {
        root.change("priority", [id, priority], null);
    }

    // `done` gets what was removed, to hand back to restore
    function remove(ids: var, done: var): void {
        if (root.smart) {
            root.change("rm", ids, (ok, out) => done?.(ok ? out : []));
            return;
        }
        const gone = ids.map(id => ({
                    "index": Number(id),
                    "task": root._file[Number(id)]
                }));
        root._plain(l => ids.map(Number).sort((a, b) => b - a).forEach(i => l.splice(i, 1)));
        done?.(gone);
    }

    function restore(removed: var): void {
        if (root.smart)
            root.change("restore", [JSON.stringify(removed)], null);
        else
            root._plain(l => removed.forEach(r => l.splice(Math.min(r.index, l.length), 0, r.task)));
    }

    // the moment's time as the clock shows it, empty for a day with no time
    function when(task: var): string {
        const due = task?.due ?? "";
        if (due.length <= 10)
            return "";
        return Qt.locale().toString(new Date(`${due}:00`), Config.options.time.format);
    }

    // the plain list, with no koompi-todo: the file as it is, ids are places
    property var _file: []
    property bool _fileRead: false
    function _plain(edit: var): void {
        if (!root._fileRead)
            return;
        const l = root._file.slice();
        edit(l);
        root._file = l;
        todoFileView.setText(JSON.stringify(l));
        root._show();
    }
    function _show(): void {
        if (!root.smart)
            root.list = root._file.map((t, i) => Object.assign({}, t, {
                        "id": String(i),
                        "section": "none",
                        "line": t.content
                    }));
    }

    Process {
        id: server
        command: ["bash", "-c", 'if [ -x "$1" ]; then exec "$1" serve; fi; exit 127', "bash", root.binary]
        running: true
        stdinEnabled: true

        stdout: SplitParser {
            onRead: line => {
                let reply;
                try {
                    reply = JSON.parse(line);
                } catch (e) {
                    return;
                }
                const done = root._waiting[reply.tag];
                delete root._waiting[reply.tag];
                if (!reply.ok)
                    console.warn("[To Do]", reply.error);
                done?.(reply.ok === true, reply.out, reply.error ?? "");
            }
        }
        stderr: SplitParser {
            onRead: line => console.warn("[To Do]", line)
        }

        onRunningChanged: {
            if (server.running) {
                root.refresh();
                return;
            }
            root.ready = false;
            const waiting = root._waiting;
            root._waiting = {};
            for (const tag in waiting)
                waiting[tag](false, null, "koompi-todo stopped before it answered");
            todoFileView.reload();
        }
        onExited: exitCode => {
            if (exitCode === 127)
                return;
            restart.interval = Math.min(60000, 1000 * Math.pow(2, root._failures));
            root._failures++;
            restart.start();
        }
    }

    Timer {
        id: restart
        interval: 1000
        onTriggered: server.running = true
    }

    // Today, Tomorrow and Overdue move at midnight, and after a suspend that slept through it
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            if (Qt.formatDate(new Date(), "yyyy-MM-dd") !== root._day)
                root.refresh();
        }
    }

    FileView {
        id: todoFileView
        path: Qt.resolvedUrl(root.filePath)
        watchChanges: true
        onFileChanged: root.refresh()
        onLoaded: {
            if (root.smart)
                return;
            try {
                const read = JSON.parse(todoFileView.text() || "[]");
                if (!Array.isArray(read))
                    throw new Error("not a list");
                root._file = read;
                root._fileRead = true;
                root._show();
            } catch (e) {
                // half a write, or not a to-do list: keep what is shown and touch nothing
                console.warn("[To Do] " + root.filePath + " is not a to-do list, left as it is: " + e);
            }
        }
        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound) {
                root._file = [];
                root._fileRead = true;
                root._show();
            }
        }
    }
}
