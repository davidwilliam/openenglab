// Archived early prototype, kept for the record. PCM stands for progressive context management;
// "Project Context Memory" was an earlier name. This code targets an older OpenCode plugin interface
// and does not run on OpenCode 2.6.7. The current implementation is in plugins/.
// pcm_plugin.ts - Native OpenCode Plugin for PCM Transformation

/**
 * PCM (Project Context Memory) Transformation Plugin
 *
 * This plugin transforms system prompts by removing Skills and Code Mode sections
 * to reduce prompt size and improve performance, eliminating the need for a
 * temporary Python reverse proxy.
 */

import type { Plugin } from "@opencode-ai/plugin";

export const PcmPlugin: Plugin = async (input) => {
  const { client, project, directory, worktree, serverUrl, $ } = input;

  return {
    // Hook for transforming system prompts before model inference
    "experimental.chat.system.transform": async (input, output) => {
      const { sessionID, model } = input;
      const { system } = output;

      // Log the transformation for debugging
      console.log(`[PCM Plugin] Transforming system prompt for model: ${model.id}`);

      // Process each system message
      const transformedSystem = system.map(msg => {
        if (typeof msg === 'string') {
          return transformSystemPrompt(msg);
        }
        return msg;
      });

      // Update the output with transformed system prompts
      output.system = transformedSystem;
    }
  };
};

/**
 * Transform a system prompt by removing Skills and Code Mode sections
 * @param {string} content - Original system prompt content
 * @returns {string} Transformed system prompt content
 */
function transformSystemPrompt(content: string): string {
  if (!content || typeof content !== 'string') {
    return content;
  }

  // Log original size
  const originalSize = content.length;
  console.log(`[PCM Plugin] Original system prompt size: ${originalSize} characters`);

  try {
    // Define the patterns to identify and remove sections
    const patternAStart = /# Code Mode/g;
    const patternBStart = /Skills provide specialized instructions/g;
    const patternBEnd = /<\/available_skills>/g;

    // Check if each delimiter occurs exactly once
    const aMatches = content.match(patternAStart);
    const bStartMatches = content.match(patternBStart);
    const bEndMatches = content.match(patternBEnd);

    const aCount = aMatches ? aMatches.length : 0;
    const bStartCount = bStartMatches ? bStartMatches.length : 0;
    const bEndCount = bEndMatches ? bEndMatches.length : 0;

    if (aCount === 1 && bStartCount === 1 && bEndCount === 1) {
      // Find positions of delimiters
      const matchA = patternAStart.exec(content);
      const matchBStart = patternBStart.exec(content);
      const matchBEnd = patternBEnd.exec(content);

      if (matchA && matchBStart && matchBEnd) {
        // Verify ordering: A should come before B start, which comes before B end
        if (matchA.index < matchBStart.index && matchBStart.index < matchBEnd.index) {
          const startA = matchA.index;
          const endB = matchBEnd.index + matchBEnd[0].length;

          // Remove the sections by slicing around them
          const newContent = content.substring(0, startA) + content.substring(endB);

          // Log modified size
          const modifiedSize = newContent.length;
          console.log(`[PCM Plugin] Modified system prompt size: ${modifiedSize} characters`);

          return newContent;
        }
      }
    } else {
      console.warn(`[PCM Plugin] Section boundaries not found exactly once.
        A count: ${aCount}, B start count: ${bStartCount}, B end count: ${bEndCount}`);
    }

  } catch (error) {
    console.error(`[PCM Plugin] Error during system prompt modification: ${error}`);
  }

  // Return original content if transformation fails
  return content;
}

// Export for use in plugin configuration
export default PcmPlugin;