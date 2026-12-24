# PCM (Project Context Memory) Plugin for OpenCode

Archived. This document describes an early prototype and is kept for the record. PCM stands for progressive context management; "Project Context Memory" was an earlier name. The interfaces described here do not match OpenCode 2.6.7, where system parts are objects with a `text` field and the context hook runs on every model request. The current implementation is in [plugins](../../../plugins/).

This plugin eliminates the need for a temporary Python reverse proxy by implementing native system prompt transformation within OpenCode's plugin architecture.

## Overview

The PCM plugin transforms system prompts by removing Skills and Code Mode sections, which reduces prompt size and improves performance. This approach replaces the `pcm_proxy.py` that was previously used as a temporary solution.

## Features

- **Native Integration**: Uses OpenCode's built-in `experimental.chat.system.transform` hook
- **Model Scoping**: Can be configured to apply transformations to specific models/providers
- **Preserves Functionality**: Maintains all tool definitions, user instructions, project instructions and permissions
- **Performance Improvement**: Reduces prompt size by removing redundant sections

## Installation

1. Place the plugin file in your OpenCode plugins directory:
   ```
   ~/.config/opencode/plugins/
   ```

2. Configure OpenCode to use the plugin by adding it to your `opencode.json`:
   ```json
   {
     "plugins": [
       {
         "name": "pcm-plugin",
         "path": "~/.config/opencode/plugins/pcm_plugin.js"
       }
     ]
   }
   ```

## How It Works

The plugin uses the `experimental.chat.system.transform` hook to intercept system prompts before they're sent to the model. It:

1. Identifies sections marked by "# Code Mode" and "Skills provide specialized instructions" delimiters
2. Verifies each delimiter occurs exactly once in the correct order
3. Removes the identified sections from the prompt
4. Preserves all other content including tool definitions, user instructions, and project context

## Benefits Over Python Proxy

- **No External Dependencies**: Eliminates need for Python and HTTP server
- **Lower Latency**: Direct transformation within OpenCode process
- **Better Integration**: Native OpenCode plugin architecture
- **Easier Maintenance**: Single JavaScript/TypeScript file vs. separate proxy service

## Configuration

The plugin can be configured to target specific models or providers by modifying the hook implementation to check model information in the input.

## Testing

To test the plugin:

1. Start OpenCode with the plugin enabled
2. Initiate a chat session
3. Check console output for transformation logs
4. Verify that prompt size is reduced as expected

## Limitations

- Requires OpenCode version 1.2.15 or later with experimental hooks support
- Transformation only works when delimiters are present exactly once in correct order
- May need adjustments if your specific system prompts have different formatting

## Compatibility

This plugin is designed for OpenCode 1.2.15 and should be compatible with the Qwen3-Coder-30B-A3B-Instruct model used in this project.