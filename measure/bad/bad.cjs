// Loaded before the website in the versions that are bad on purpose. The two addresses that Kubernetes asks go
// on saying that all is well: a version that looks healthy and is not is the harder case.

const http = require("node:http");
// Only the website is bad. The change to the tables, which uses the same image, runs as always.
const kind = process.argv[1]?.endsWith("server.js") ? process.env.BAD : undefined;

if (kind === "broken") {
  console.error("This version cannot start.");
  process.exit(1);
}

const emit = http.Server.prototype.emit;
http.Server.prototype.emit = function (event, request, answer, ...rest) {
  if (event !== "request" || /^\/api\/(alive|ready)/.test(request.url)) return emit.call(this, event, request, answer, ...rest);
  if (kind === "errors" && Math.random() < 0.3) {
    answer.writeHead(500).end("Bad on purpose");
    return true;
  }
  if (kind === "slow") {
    setTimeout(() => emit.call(this, event, request, answer, ...rest), 1500);
    return true;
  }
  return emit.call(this, event, request, answer, ...rest);
};
