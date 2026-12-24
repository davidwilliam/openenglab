# Research Report: Native OpenCode Plugin for PCM Transformation

Archived. This document describes an early prototype and is kept for the record. PCM stands for progressive context management; "Project Context Memory" was an earlier name. The interfaces described here do not match OpenCode 2.6.7, where system parts are objects with a `text` field and the context hook runs on every model request. The current implementation is in [plugins](../../plugins/).

## Executive Summary

This research investigates whether a native OpenCode plugin can implement Project Context Memory (PCM) transformation to eliminate the need for a temporary Python reverse proxy that reduces system prompts by removing Skills and Code Mode sections.

## Technical Findings

### 1. OpenCode Version Analysis
The installed version is **OpenCode v2.6.7**, not v1.2.15 as previously assumed. This is a significant architectural difference from the V1 environment.

### 2. Plugin Architecture - V2 vs V1
- **V1**: Plugins returned objects with hooks and tools directly
- **V2**: Plugins must export a definition with an `id` and `setup(ctx)` function that registers hooks through the context

### 3. Available Hooks for System Prompt Transformation
Based on official documentation, the following hooks are available:

#### V2 Context Hooks
- ctx.session.hook("context", ...): Allows transformation of system prompts before model inference
- ctx.session.hook("prompt", ...): Transforms user messages (for user input)
- ctx.session.hook("model.request", ...): Transforms model request headers

### 4. Hook Function Signatures and Capabilities

#### Context Hook Usage in V2
In V2, the hook function signature is:
```ts
(event: { system: string[]; options: any }) => Promise<void>
```

The hook receives a single mutable event object that contains:
- event.system: Array of system prompt messages that can be modified
- event.options: Model options that can be modified
- The callback modifies the event object directly rather than receiving separate input/output parameters

The hook runs immediately before an agent model request, not during session admission.

### 5. Model Scoping Capability
In V2, model information is available through the context and can be used to scope transformations:
```ts
{
  "id": "qwen3-coder:30b",
  "provider": "ollama",
  "name": "Qwen3-Coder-30B-A3B-Instruct"
}
```

The model information is accessible through the context within the hook callback.

### 6. Migration Path from V1 to V2
The migration guide shows:
- V1 plugins returned objects directly
- V2 plugins export a definition with `id` and `setup(ctx)`
- Plugin configuration format changed
- Hook registration moved from direct return to `ctx.session.hook()` calls within setup function

### 7. Limitations and Considerations
1. Timing: Hook runs immediately before an agent model request, not during session admission
2. Scope: Can target specific models using the model information available in the context
3. Persistence: Changes made to system prompts are persistent for the session
4. Error Handling: The hook must be retry-safe as mentioned in documentation

## Official Documentation References

1. OpenCode Plugins Documentation: https://opencode.ai/docs/plugins/
2. Building OpenCode Plugins - Server Hooks: https://opencode.ai/docs/build/plugins/server/
3. Migrating from V1 to V2 Plugins: https://opencode.ai/docs/build/plugins/migrate-v1/

## Technical Claims Verification

### Previous Claims Reassessed:
- ❌ Hook Availability: The experimental.chat.system.transform hook no longer exists in V2 - it has been replaced with ctx.session.hook("context", ...)
- ❌ Version Assumption: OpenCode v1.2.15 was incorrect - actual version is v2.6.7
- ✅ Model Scoping: Hook receives model information enabling specific targeting (though the mechanism has changed)
- ❌ Implementation: No actual implementation was provided as requested

## Conclusion

Yes, a native OpenCode plugin can implement PCM transformation to eliminate the Python proxy. However, the approach has changed in V2:

- The `experimental.chat.system.transform` hook no longer exists in V2 - it has been replaced with `ctx.session.hook("context", ...)`
- The plugin architecture requires using `setup(ctx)` function to register hooks
- System prompts can still be transformed using the new context hook mechanism
- Model scoping is still possible but implemented through different mechanisms

The research confirms that native plugin implementation is technically feasible and recommended over external proxy solutions, though the specific implementation details have changed in V2.

## Recommendations

1. Use V2 plugin architecture with proper setup function and ctx.session.hook("context", ...) registration
2. Implement the hook to identify and remove Skills/Code Mode sections using regex patterns
3. Leverage model information for scoping transformations (though the mechanism has changed from V1)
4. Ensure error handling and retry safety per documentation requirements
5. Note that the experimental.chat.system.transform hook no longer exists in V2 - use ctx.session.hook("context", ...) instead

## Future Work

The research confirms that native plugin implementation is technically feasible and recommended over external proxy solutions, but actual implementation would require:
1. V2 plugin structure implementation using setup function and proper hook registration
2. Proper testing within OpenCode v2 environment
3. Performance validation
4. Adapting to the new hook mechanism for system prompt transformation