import path from 'node:path';
import {atomicJson} from './usage.mjs';

const count = value => Number.isSafeInteger(value) && value >= 0 ? value : null;

let raw = '';
try {
  process.stdin.setEncoding('utf8');
  for await (const chunk of process.stdin) {
    raw += chunk;
    if (raw.length > 1024 * 1024) process.exit(0);
  }
  const state = JSON.parse(raw);
  const context = state.context_window;
  if (!(state.conversation_id || state.session_id) || !context) process.exit(0);
  const input = count(context.total_input_tokens);
  const output = count(context.total_output_tokens);
  if (input === null && output === null) process.exit(0);

  const current = context.current_usage;
  const model = typeof state.model?.display_name === 'string'
    ? state.model.display_name.replace(/[\x00-\x1f\x7f]/g, '').trim().slice(0, 100) : '';
  atomicJson(path.join(process.argv[2], 'token-usage.json'), {
    at: Date.now(), model, input, output, contextSize: count(context.context_window_size),
    lastInput: count(current?.input_tokens), lastOutput: count(current?.output_tokens),
    lastCacheRead: count(current?.cache_read_input_tokens),
    lastCacheCreation: count(current?.cache_creation_input_tokens)
  });
  process.stdout.write('Gemini Niang · in '+(input ?? '–')+' / out '+(output ?? '–')+' tokens\n');
} catch {
  // A missing or malformed snapshot must not interrupt the CLI.
}
