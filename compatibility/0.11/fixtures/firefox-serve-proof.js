import { randomBytes } from "node:crypto";
import { writeFileSync } from "node:fs";

const [source, portFile, resultFile] = process.argv.slice(2);
const marker = randomBytes(12).toString("hex");
const fixture = (await Bun.file(source).text()) + `<script>
    fetch("/result", {
        method: "POST",
        body: JSON.stringify({ marker: ${JSON.stringify(marker)}, result: document.querySelector("#openmac-result").textContent })
    });
</script>`;

const server = Bun.serve({
    hostname: "127.0.0.1",
    port: 0,
    async fetch(request) {
        const path = new URL(request.url).pathname;
        if (path === "/" && request.method === "GET") {
            return new Response(fixture, { headers: { "Content-Type": "text/html; charset=utf-8" } });
        }
        if (path === "/result" && request.method === "POST" && /Firefox\/161\.0\b/.test(request.headers.get("User-Agent") ?? "")) {
            const report = await request.json();
            if (report.marker === marker && report.result === "42") {
                writeFileSync(resultFile, "42\n", { mode: 0o600 });
                return new Response(null, { status: 204 });
            }
        }
        return new Response(null, { status: 404 });
    }
});
writeFileSync(portFile, `${server.port}\n`, { mode: 0o600 });
