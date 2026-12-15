import qs.services
import QtQuick

/**
 * The `todo` tool (declared in ToolRegistry.qml): the assistant reads and adds to the to-do list through koompi-todo,
 * the same writer the island uses, so a task added by voice or by Ask shows in the island at once and gets its
 * reminder. The model writes the day, time and priority as words koompi-todo reads; a request in Khmer is put into
 * them by the model. No delete: a task goes only by the user's own hand. `engine` is the Ai facade.
 */
QtObject {
    id: root

    property QtObject engine

    function row(t: var): string {
        return [t.id, t.content, (t.due ?? "").replace("T", " "), ["", "high", "medium", "low"][t.priority ?? 0], t.repeat ?? "", t.done ? "done" : ""]
            .filter(s => s.length > 0).join(" · ");
    }

    function handle(args: var): void {
        const runner = root.engine.toolRunner;
        const callId = runner._currentCallId;
        const said = text => {
            runner._currentCallId = callId;
            runner.addToolResult("todo", text, false);
            runner.runNextCall();
        };
        // a model may send an id as a number
        const op = String(args.op ?? "");
        const argv = op === "add" ? [String(args.line ?? "")] : op === "list" ? [] : [String(args.id ?? "")];
        if (!Todo.smart) {
            said("The to-do list is not available on this computer.");
            return;
        }
        if (!["list", "add", "done", "undone", "postpone"].includes(op) || argv.some(a => a.trim().length === 0)) {
            said("Invalid arguments: `op` is list, add, done, undone or postpone; add needs `line`, the others but list need `id`.");
            return;
        }
        Todo.change(op, argv, (ok, out, error) => {
            if (!ok)
                said(`Failed: ${error || "koompi-todo did not answer"}.${String(error).startsWith("no task") ? " List first." : ""}`);
            else if (op === "list")
                said(out.tasks.length > 0 ? `now ${out.now}\n${out.tasks.map(root.row).join("\n")}` : "The list is empty.");
            else
                said(`${({"add": "Added", "done": "Done", "undone": "Open again"})[op] ?? "Put off a day"}: ${root.row(out)}`);
        });
    }
}
