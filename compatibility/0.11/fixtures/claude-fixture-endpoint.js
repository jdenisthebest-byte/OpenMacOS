import { randomBytes } from "node:crypto";
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [claude] = process.argv.slice(2);
const work = mkdtempSync(join(tmpdir(), "openmac-claude-"));
const project = join(work, "project");
const settings = join(work, "settings");
const path = join(project, "context.txt");
const marker = randomBytes(12).toString("hex");
const toolID = "toolu_openmac_read_fixture";
const messageID = "msg_openmac_fixture";
const usage = { input_tokens: 8, output_tokens: 12 };
let proved = false;

function message(model, content, reason) {
    return { id: messageID, type: "message", role: "assistant", model, content,
        stop_reason: reason, stop_sequence: null, usage };
}

function eventBody(model, toolCall) {
    const events = [{ type: "message_start", message: message(model, [], null) }];
    const block = toolCall
        ? { type: "tool_use", id: toolID, name: "Read", input: {} }
        : { type: "text", text: "" };
    const delta = toolCall
        ? { type: "input_json_delta", partial_json: JSON.stringify({ file_path: path }) }
        : { type: "text_delta", text: "OPENMAC_LOCAL_READ_COMPLETE" };
    events.push(
        { type: "content_block_start", index: 0, content_block: block },
        { type: "content_block_delta", index: 0, delta },
        { type: "content_block_stop", index: 0 },
        { type: "message_delta", delta: { stop_reason: toolCall ? "tool_use" : "end_turn",
            stop_sequence: null }, usage: { output_tokens: 12 } },
        { type: "message_stop" }
    );
    return events.map(event => "event: " + event.type + "\ndata: " +
        JSON.stringify(event) + "\n\n").join("");
}

function serve() {
    return Bun.serve({
        hostname: "127.0.0.1",
        port: 0,
        async fetch(request) {
            const pathname = new URL(request.url).pathname;
            if (pathname === "/v1/messages/count_tokens") {
                return Response.json({ input_tokens: 8 });
            }
            if (pathname !== "/v1/messages" || request.method !== "POST") {
                return new Response("Unsupported test route", { status: 404 });
            }
            const input = await request.json();
            const results = (input.messages ?? [])
                .flatMap(item => Array.isArray(item.content) ? item.content : [])
                .filter(item => item.type === "tool_result" && item.tool_use_id === toolID);
            const read = results.some(result => !result.is_error &&
                JSON.stringify(result.content).includes(marker));
            if (results.length && !read) {
                return Response.json({ type: "error", error: {
                    type: "invalid_request_error", message: "Read result did not contain the file marker"
                } }, { status: 400 });
            }
            if (!read && !(input.tools ?? []).some(tool => tool.name === "Read")) {
                return Response.json({ type: "error", error: {
                    type: "invalid_request_error", message: "Read tool unavailable"
                } }, { status: 400 });
            }
            if (read) proved = true;
            if (input.stream) {
                return new Response(eventBody(input.model, !read), {
                    headers: { "Content-Type": "text/event-stream", "Cache-Control": "no-cache" }
                });
            }
            const content = read ? [{ type: "text", text: "OPENMAC_LOCAL_READ_COMPLETE" }]
                : [{ type: "tool_use", id: toolID, name: "Read", input: { file_path: path } }];
            return Response.json(message(input.model, content, read ? "end_turn" : "tool_use"));
        }
    });
}

let server;
try {
    mkdirSync(project);
    mkdirSync(settings);
    writeFileSync(path, `OpenMac fixture marker ${marker}\n`, { mode: 0o600 });
    server = serve();
    const child = Bun.spawn([claude, "--print", `Read ${path} and return its contents.`,
        "--output-format", "json", "--no-session-persistence", "--tools", "Read", "--allowedTools", "Read"], {
        cwd: project,
        env: { ...process.env, ANTHROPIC_BASE_URL: `http://127.0.0.1:${server.port}`,
            ANTHROPIC_API_KEY: "openmac-local-fixture", CLAUDE_CONFIG_DIR: settings,
            CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC: "1" },
        stdout: "pipe", stderr: "inherit",
    });
    const [reply, exit] = await Promise.all([new Response(child.stdout).text(), child.exited]);
    const result = reply.trim().startsWith("{") ? JSON.parse(reply) : null;
    if (exit !== 0 || !proved || result?.is_error || result?.result !== "OPENMAC_LOCAL_READ_COMPLETE") {
        console.error(reply.trim());
        throw new Error(`Claude fixture failed (exit ${exit}, file read confirmed ${proved})`);
    }
    console.log("OPENMAC_WORKFLOW claude local-file-read simulated-api");
} finally {
    server?.stop(true);
    rmSync(work, { recursive: true, force: true });
}
