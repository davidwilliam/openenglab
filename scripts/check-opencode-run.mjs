#!/usr/bin/env node

import { readFileSync } from "node:fs";

function fail(message) {
  console.error(message);
  process.exit(1);
}

const args = process.argv.slice(2);
const sequentialMode = args.includes("--sequential");
const expectedTools = args.filter((arg) => arg !== "--sequential");

if (
  expectedTools.length === 0 ||
  expectedTools.some((tool) => tool === "" || tool.startsWith("-"))
) {
  console.error(`Usage: node ${process.argv[1]} [--sequential] <tool1> [<tool2> ...]`);
  process.exit(2);
}

let events;

try {
  const input = readFileSync(0, "utf8");
  events = input
    .split("\n")
    .map((line) => line.trim())
    .filter((line) => line.length > 0)
    .map((line) => JSON.parse(line));
} catch {
  fail("Failed to parse input as JSON lines");
}

if (events.length === 0) {
  fail("No events received");
}

const finalEvent = events[events.length - 1];

if (finalEvent?.type !== "step_finish" || finalEvent?.part?.reason !== "stop") {
  fail("Final event must be of type step_finish with reason 'stop'");
}

let textBuffer = "";
let toolNames = [];
let toolSeenInStep = false;

for (let i = 1; i <= events.length; i++) {
  const event = events[i - 1];
  if (typeof event?.sessionID !== "string" || event.sessionID === "") {
    fail("Invalid sessionID");
  }
  if (i > 1 && event.sessionID !== events[0].sessionID) {
    fail("Session ID mismatch");
  }
  if (event.type === "error" || event.type === undefined) {
    fail("Invalid event type");
  }
  if (event.type === "text") {
    if (typeof event.part?.text !== "string") {
      fail("Missing text in text event");
    }
    textBuffer += event.part.text;
  } else if (event.type === "tool_use") {
    if (sequentialMode && toolSeenInStep) {
      fail("Multiple tool calls in one step");
    }
    toolSeenInStep = true;

    if (event.part?.state?.status !== "completed") {
      fail("Tool use not completed");
    }
    toolNames.push(event.part.tool);
  }

  if (event.type === "step_finish") {
    toolSeenInStep = false;
  }

  if (
    event.type !== "step_finish" &&
    event.type !== "text" &&
    event.type !== "tool_use" &&
    event.type !== "step_start"
  ) {
    fail("Invalid event type");
  }
  if (event.type === "step_finish" && i < events.length) {
    if (event.part?.reason !== "tool-calls") {
      fail("Non-final step finish must have tool-calls reason");
    }
  }
}
// A tag counts when followed by =, >, /, whitespace or the end of the text.
if (/<\/?(?:function|tool_call|parameter)(?=[=>/\s]|$)/i.test(textBuffer)) {
  fail("Tool markup found in assistant text");
}
if (toolNames.length !== expectedTools.length) {
  fail("Tool sequence length mismatch");
}
for (let i = 0; i < expectedTools.length; i++) {
  if (toolNames[i] !== expectedTools[i]) {
    fail("Tool sequence mismatch");
  }
}
console.log("Tool sequence verified");
