import path from 'node:path';
import {atomicJson} from './usage.mjs';

let input='';
process.stdin.setEncoding('utf8');
for await (const chunk of process.stdin) {
  input+=chunk;
  if(input.length>1024*1024)break;
}
try {
  const event=JSON.parse(input);
  if(event.terminationReason==='model_stop' && event.fullyIdle!==false && !event.error &&
     typeof event.conversationId==='string' && event.conversationId.length<=100 &&
     event.conversationId && Number.isSafeInteger(event.executionNum)) {
    atomicJson(path.join(process.argv[2],'completion-event.json'),{
      type:'completion',sessionId:event.conversationId,turnId:String(event.executionNum),endedAt:Date.now()
    });
  }
} catch {}
// Always allow the agent to stop.
process.stdout.write('{}\n');
