import asyncio
import json

from mcp.server import Server
from mcp.server.context import ServerRequestContext
from mcp.server.stdio import stdio_server
from mcp.types import TextContent, Tool, CallToolResult, ListToolsResult, PaginatedRequestParams, CallToolRequestParams

from roles import get_role_info, list_roles, pkg_actions
from runlog import NotifyFn, done_path, format_status
from runner import MAX_FORKS, build_wm_command, validate_arguments, default_limit, format_command, merge_sensitive_vars, validate_extra_vars, validate_forks, run_command, run_status, start_run, wait_run

app = Server("win-workman")


def _get_tools() -> list[Tool]:
    actions, default_action = pkg_actions()
    common_actions = ", ".join(
        f"{a} (default)" if a == default_action else a for a in actions
    )
    return [
        Tool(
            name="get_role_info",
            description=(
                "Returns display name, common package actions, custom actions, configurable "
                "defaults, and notes for a single win_workman role. Call this before run_tasks "
                "when you need to know what actions a role supports or which extra vars it "
                "accepts. Common actions carry 'handled_by': 'pkg_utils' for the shared "
                "implementation, or the role name when the role reimplements that action."
            ),
            inputSchema={
                "type": "object",
                "properties": {
                    "role": {
                        "type": "string",
                        "description": f"Role name. Available: {', '.join(list_roles())}.",
                    }
                },
                "required": ["role"],
                "additionalProperties": False,
            },
        ),
        Tool(
            name="run_tasks",
            description=(
                "Run one or more win_workman tasks on an Ansible host or group "
                "through the lineadicomando.win_workman.win_workman playbook. "
                f"Available roles: {', '.join(list_roles())}. "
                "Task format: <role> or <role>-<action> (e.g. chrome, chrome-off, chkdsk). "
                f"Common actions for package roles: {common_actions}. "
                "Per-user roles (install_scopes contains 'usr' in get_role_info) take "
                "<role>-usr-<verb>[-<user>[+<user>...]], e.g. zed-usr-on-student-alice+student-bob: "
                "the install is deferred to each user's next logon. "
                "Roles may add custom actions or reimplement a common one: "
                "call get_role_info for the full list of a given role."
            ),
            inputSchema={
                "type": "object",
                "properties": {
                    "t": {
                        "type": "array",
                        "items": {"type": "string", "minLength": 1},
                        "minItems": 1,
                        "description": (
                            "List of tasks to run. "
                            "E.g. [\"chrome\"] or [\"chrome-info\", \"chrome-on\"]"
                        ),
                    },
                    "l": {
                        "type": "string",
                        "description": (
                            "Ansible limit: single hostname or group name. "
                            "E.g. 'teacher', 'students', 'win_managed'. "
                            "Default 'win_managed', the group of the managed Windows PCs "
                            "('lab_win' in an inventory that still uses the old name): "
                            "an inventory also holds hosts these tasks must not reach, "
                            "such as a domain controller. 'all' has to be asked for."
                        ),
                        "default": "win_managed",
                    },
                    "inventory": {
                        "type": "string",
                        "description": "Inventory name under inventories/.",
                        "default": "school",
                    },
                    "extra_vars": {
                        "type": "object",
                        "description": (
                            "Role variables for this run, passed as Ansible extra vars "
                            "(highest precedence). E.g. {\"win_workman_usr_targets\": "
                            "[\"Domain Users\"]} or {\"win_workman_shutdown_timeout\": 60}. "
                            "get_role_info lists each role's variables under 'defaults'. "
                            "Values are data, never templated. 't', 'todo', the task list "
                            "variables and ansible_* connection variables are refused."
                        ),
                    },
                    "sensitive_vars": {
                        "type": "object",
                        "description": (
                            "Role variables that are secrets: passwords, licence codes. "
                            "Same shape and rules as extra_vars and merged with it, but "
                            "handed to ansible-playbook through a private file instead of "
                            "the command line, and masked in the run log, in the output "
                            "and in a preview. E.g. {\"win_workman_autologon_password\": "
                            "\"...\"}. Never put a secret in extra_vars."
                        ),
                    },
                    "forks": {
                        "type": "integer",
                        "description": (
                            "Hosts worked on in parallel (ansible -f). Omit it to keep "
                            "the configured value, 5 unless ansible.cfg or ANSIBLE_FORKS "
                            "say otherwise; set it to the number of hosts to run a whole "
                            "lab at once instead of five at a time."
                        ),
                        "minimum": 1,
                        "maximum": MAX_FORKS,
                    },
                    "preview": {
                        "type": "boolean",
                        "description": (
                            "If true, returns the Ansible command without executing it. "
                            "Use this to show the user what will run and ask for confirmation."
                        ),
                        "default": False,
                    },
                    "background": {
                        "type": "boolean",
                        "description": (
                            "If true, start the run and return its run id immediately "
                            "instead of waiting for it to finish, then follow it with "
                            "run_status. Use this for runs over a whole lab, which take "
                            "minutes, so their output can be reported as it arrives."
                        ),
                        "default": False,
                    },
                },
                "required": ["t"],
            },
        ),
        Tool(
            name="run_status",
            description=(
                "Read the log of a run started with background=true: the new output "
                "since a given line, and whether the run is still going. "
                "Poll this to follow a lab-wide run while it runs."
            ),
            inputSchema={
                "type": "object",
                "properties": {
                    "run": {
                        "type": "string",
                        "description": (
                            "Run id, as returned by a background run. "
                            "'latest' (the default) is the most recent run."
                        ),
                        "default": "latest",
                    },
                    "since_line": {
                        "type": "integer",
                        "description": (
                            "Line to resume from: pass the since_line the previous "
                            "call reported, to get only what is new."
                        ),
                        "default": 0,
                    },
                    "max_lines": {
                        "type": "integer",
                        "description": "Most lines to return in one call.",
                        "default": 200,
                    },
                },
            },
        ),
        Tool(
            name="wait_run",
            description=(
                "Wait for a run started with background=true and return its output "
                "once it ends. Prefer this over polling run_status in a loop: it "
                "comes back the moment the run finishes, so a long run cannot be "
                "started and then forgotten. If the wait runs out first, the result "
                "is still marked running and says where to resume — call again to "
                "keep waiting."
            ),
            inputSchema={
                "type": "object",
                "properties": {
                    "run": {
                        "type": "string",
                        "description": (
                            "Run id, as returned by a background run. "
                            "'latest' (the default) is the most recent run."
                        ),
                        "default": "latest",
                    },
                    "timeout": {
                        "type": "integer",
                        "description": (
                            "Seconds to wait before returning with the run still "
                            "going. Clamped to 5..3600."
                        ),
                        "default": 900,
                    },
                    "since_line": {
                        "type": "integer",
                        "description": (
                            "Line to resume from: pass the since_line the previous "
                            "call reported, to get only what is new."
                        ),
                        "default": 0,
                    },
                    "max_lines": {
                        "type": "integer",
                        "description": "Most lines to return in one call.",
                        "default": 200,
                    },
                },
            },
        ),
    ]


def _progress_notifier(ctx: ServerRequestContext) -> NotifyFn | None:
    """Relay a run's output as progress notifications, if the client wants them.

    Clients opt in per request by sending a progress token; without one there
    is nobody to notify and the run streams to its log file only.
    """
    token = (ctx.meta or {}).get("progress_token")
    if token is None:
        return None

    async def notify(progress: int, message: str) -> None:
        await ctx.session.send_progress_notification(
            progress_token=token,
            progress=progress,
            message=message,
            related_request_id=ctx.request_id,
        )

    return notify


async def handle_list_tools(ctx: ServerRequestContext, params: PaginatedRequestParams) -> ListToolsResult:
    return ListToolsResult(tools=_get_tools())


async def handle_call_tool(ctx: ServerRequestContext, params: CallToolRequestParams) -> CallToolResult:
    name = params.name
    arguments = params.arguments or {}

    error = validate_arguments(_get_tools(), name, arguments)
    if error:
        return CallToolResult(content=[TextContent(type="text", text=f"Error: {error}")], isError=True)

    if name == "get_role_info":
        role = arguments.get("role", "")
        if not role:
            return CallToolResult(content=[TextContent(type="text", text="Error: role is required")])
        try:
            data = get_role_info(role)
        except FileNotFoundError as e:
            return CallToolResult(content=[TextContent(type="text", text=f"Error: {e}")])
        return CallToolResult(content=[TextContent(type="text", text=json.dumps(data, indent=2))])

    if name == "run_tasks":
        t: list[str] = arguments.get("t", [])
        if not t:
            return CallToolResult(content=[TextContent(type="text", text="Error: t (tasks) is required")])
        inventory: str = arguments.get("inventory", "school")
        l: str = arguments.get("l") or default_limit(inventory)
        preview: bool = arguments.get("preview", False)
        extra_vars = arguments.get("extra_vars")
        sensitive_vars = arguments.get("sensitive_vars")
        forks = arguments.get("forks")
        error = (
            validate_extra_vars(extra_vars)
            or validate_extra_vars(sensitive_vars)
            or validate_forks(forks)
        )
        if error:
            return CallToolResult(content=[TextContent(type="text", text=f"Error: {error}")])

        extra_vars, redact = merge_sensitive_vars(extra_vars, sensitive_vars)
        cmd = build_wm_command(t, l, inventory, extra_vars, forks)

        if preview:
            return CallToolResult(content=[TextContent(
                type="text",
                text=f"Command to run:\n\n  {format_command(cmd, redact)}\n\nNo command executed.",
            )])

        label = f"win_wm-{'_'.join(t)}-{l}"

        if arguments.get("background", False):
            path = start_run(cmd, label, redact)
            return CallToolResult(content=[TextContent(
                type="text",
                text=(
                    f"Started run {path.name}\n"
                    f"[log] {path}\n\n"
                    f'Wait for it with wait_run(run="{path.name}"), which returns when it ends, '
                    f'or read it as it goes with run_status(run="{path.name}", since_line=0).\n'
                    f"[done] {done_path(path)} appears when the run ends: "
                    f"a watcher outside this session can wait on that file."
                ),
            )])

        output = await run_command(cmd, label, _progress_notifier(ctx), redact)
        return CallToolResult(content=[TextContent(type="text", text=output)])

    if name == "run_status":
        try:
            status = run_status(
                arguments.get("run", "latest"),
                int(arguments.get("since_line", 0)),
                int(arguments.get("max_lines", 200)),
            )
        except FileNotFoundError as e:
            return CallToolResult(content=[TextContent(type="text", text=f"Error: {e}")])
        return CallToolResult(content=[TextContent(type="text", text=format_status(status))])

    if name == "wait_run":
        try:
            status = await wait_run(
                arguments.get("run", "latest"),
                max(5.0, min(3600.0, float(arguments.get("timeout", 900)))),
                int(arguments.get("since_line", 0)),
                int(arguments.get("max_lines", 200)),
                _progress_notifier(ctx),
            )
        except FileNotFoundError as e:
            return CallToolResult(content=[TextContent(type="text", text=f"Error: {e}")])
        # Still running means the wait expired, not that anything is wrong:
        # point back at wait_run so the caller can simply wait again.
        tool = "wait_run" if status.running else "run_status"
        return CallToolResult(content=[TextContent(type="text", text=format_status(status, tool))])

    return CallToolResult(content=[TextContent(type="text", text=f"Unknown tool: {name}")])


app.add_request_handler("tools/list", PaginatedRequestParams, handle_list_tools)
app.add_request_handler("tools/call", CallToolRequestParams, handle_call_tool)


async def main():
    async with stdio_server() as (read_stream, write_stream):
        await app.run(read_stream, write_stream, app.create_initialization_options())


def cli():
    asyncio.run(main())


if __name__ == "__main__":
    cli()
