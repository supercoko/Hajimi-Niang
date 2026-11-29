import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';

test('Antigravity Stop hook records only completion metadata',t=>{
  const state=fs.mkdtempSync(path.join(os.tmpdir(),'gemini-hook-'));
  const file=path.join(state,'completion-event.json');
  t.after(()=>{if(fs.existsSync(file))fs.unlinkSync(file);fs.rmdirSync(state);});
  const hook=fileURLToPath(new URL('../runtime/completion-hook.mjs',import.meta.url));
  const invoke=(reason,fullyIdle)=>spawnSync(process.execPath,[hook,state],{input:JSON.stringify({
    conversationId:'test-session',executionNum:2,terminationReason:reason,fullyIdle,lastUserInput:'private'
  }),encoding:'utf8',windowsHide:true});
  assert.equal(invoke('error',true).stdout.trim(),'{}');
  assert.equal(invoke('model_stop',false).stdout.trim(),'{}');
  assert.equal(fs.existsSync(file),false);
  assert.equal(invoke('model_stop',true).stdout.trim(),'{}');
  const {endedAt,...event}=JSON.parse(fs.readFileSync(file,'utf8'));
  assert.ok(Number.isFinite(endedAt));
  assert.deepEqual(event,{type:'completion',sessionId:'test-session',turnId:'2'});
});
