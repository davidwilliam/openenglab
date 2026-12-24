#!/usr/bin/env node

import { readFileSync } from "node:fs";
import { realpathSync } from "node:fs";
import { pathToFileURL } from "node:url";

const ALLOWED = new Set(["step_start", "text", "tool_use", "step_finish"]);

/**
 * Checks one OpenCode 2.6.7 JSONL run. Returns { ok: true } when the run contains exactly the
 * expected tool calls in order, each completed, ends with a normal stop and has no tool-call
 * markup in the assistant text; otherwise { ok: false, message }.
 */
export function checkRun(input, expectedTools, { sequential = false } = {}) {
  const fail = (message) => ({ ok: false, message });
  let events;
  try {
    events = input
      .split("\n")
      .map((line) => line.trim())
      .filter((line) => line.length > 0)
      .map((line) => JSON.parse(line));
  } catch {
    return fail("Failed to parse input as JSON lines");
  }

  if (events.length === 0) return fail("No events received");

  const finalEvent = events[events.length - 1];
  if (finalEvent?.type !== "step_finish" || finalEvent?.part?.reason !== "stop") {
    return fail("Final event must be of type step_finish with reason 'stop'");
  }

  let textBuffer = "";
  const toolNames = [];
  let toolSeenInStep = false;

  for (let i = 1; i <= events.length; i++) {
    const event = events[i - 1];
    if (typeof event?.sessionID !== "string" || event.sessionID === "") return fail("Invalid sessionID");
    if (i > 1 && event.sessionID !== events[0].sessionID) return fail("Session ID mismatch");
    if (event.type === "error" || event.type === undefined) return fail("Invalid event type");
    if (event.type === "text") {
      if (typeof event.part?.text !== "string") return fail("Missing text in text event");
      textBuffer += event.part.text;
    } else if (event.type === "tool_use") {
      if (sequential && toolSeenInStep) return fail("Multiple tool calls in one step");
      toolSeenInStep = true;
      if (event.part?.state?.status !== "completed") return fail("Tool use not completed");
      toolNames.push(event.part.tool);
    }
    if (event.type === "step_finish") toolSeenInStep = false;
    if (!ALLOWED.has(event.type)) return fail("Invalid event type");
    if (event.type === "step_finish" && i < events.length && event.part?.reason !== "tool-calls") {
      return fail("Non-final step finish must have tool-calls reason");
    }
  }
  // A tag counts when followed by =, >, /, whitespace or the end of the text.
  if (/<\/?(?:function|tool_call|parameter)(?=[=>/\s]|$)/i.test(textBuffer)) {
    return fail("Tool markup found in assistant text");
  }
  if (toolNames.length !== expectedTools.length) return fail("Tool sequence length mismatch");
  for (let i = 0; i < expectedTools.length; i++) {
    if (toolNames[i] !== expectedTools[i]) return fail("Tool sequence mismatch");
  }
  return { ok: true };
}

// Command line: node check-opencode-run.mjs [--sequential] <tool1> [<tool2> ...] < run.jsonl
if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) {
  const args = process.argv.slice(2);
  const sequential = args.includes("--sequential");
  const expectedTools = args.filter((arg) => arg !== "--sequential");
  if (expectedTools.length === 0 || expectedTools.some((tool) => tool === "" || tool.startsWith("-"))) {
    console.error(`Usage: node ${process.argv[1]} [--sequential] <tool1> [<tool2> ...]`);
    process.exit(2);
  }
  const result = checkRun(readFileSync(0, "utf8"), expectedTools, { sequential });
  if (!result.ok) {
    console.error(result.message);
    process.exit(1);
  }
  console.log("Tool sequence verified");
}
