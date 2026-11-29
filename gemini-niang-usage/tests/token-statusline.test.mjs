import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';

test('CLI JSON is reduced to the latest numeric Token snapshot', t => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'gemini tokens '));
  const file = path.join(directory, 'token-usage.json');
  t.after(() => {
    if (fs.existsSync(file)) fs.unlinkSync(file);
    fs.rmdirSync(directory);
  });
  const script = fileURLToPath(new URL('../runtime/token-statusline.mjs', import.meta.url));
  const args = {encoding:'utf8', windowsHide:true};
  const run = value => {
    const input = JSON.stringify(value);
    if (process.platform !== 'win32') return spawnSync(process.execPath, [script, directory], {...args, input});
    const command = '""'+[process.execPath, script, directory].join('" "')+'""';
    return spawnSync(process.env.ComSpec, ['/d','/c',command], {...args, input, windowsVerbatimArguments:true});
  };
  assert.equal(run({context_window:{total_input_tokens:100}}).status, 0);
  assert.equal(fs.existsSync(file), false);
  const report = {
    conversation_id:'private id', email:'private@example.test', transcript_path:'private path',
    model:{display_name:'Fixture model'},
    context_window:{total_input_tokens:15,total_output_tokens:0,context_window_size:300,
      current_usage:{input_tokens:4,output_tokens:0,cache_read_input_tokens:2,cache_creation_input_tokens:0}}
  };
  const result = run(report);
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /in 15 \/ out 0/);
  const {at,...snapshot} = JSON.parse(fs.readFileSync(file,'utf8'));
  assert.ok(Number.isSafeInteger(at));
  assert.deepEqual(snapshot,{model:'Fixture model',input:15,output:0,contextSize:300,lastInput:4,lastOutput:0,lastCacheRead:2,lastCacheCreation:0});
  report.context_window.total_input_tokens = 20;
  assert.equal(run(report).status, 0);
  assert.equal(JSON.parse(fs.readFileSync(file,'utf8')).input, 20);
});
