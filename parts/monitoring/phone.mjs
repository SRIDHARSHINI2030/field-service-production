// Stands in for the phone of the person who is called at night. It only writes down what came and when:
// GET / gives the list. A real company puts the address of its own service into values.yaml instead.
import { createServer } from "node:http";

const calls = [];

createServer((request, answer) => {
  if (request.method !== "POST") {
    answer.setHeader("Content-Type", "application/json");
    answer.end(JSON.stringify(calls));
    return;
  }
  let text = "";
  request.on("data", (part) => { text += part; });
  request.on("end", () => {
    for (const { status, labels, annotations, startsAt } of JSON.parse(text).alerts) {
      const call = { at: new Date().toISOString(), status, level: labels.level, alert: labels.alertname, "true since": startsAt, text: annotations.summary };
      calls.push(call);
      console.log(JSON.stringify(call));
    }
    if (calls.length > 1000) calls.splice(0, calls.length - 1000);
    answer.end();
  });
}).listen(8080);
