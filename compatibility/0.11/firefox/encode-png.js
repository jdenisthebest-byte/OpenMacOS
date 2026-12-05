const path = process.argv[2];
const data = Buffer.from(await Bun.file(path).arrayBuffer());
if (data.subarray(0, 8).toString("hex") !== "89504e470d0a1a0a") {
    throw new Error("Firefox did not produce a PNG");
}
console.log("OPENMAC_WORKFLOW firefox local-page-png " + data.length + " bytes");
console.log("OPENMAC_PNG firefox " + data.toString("base64"));
