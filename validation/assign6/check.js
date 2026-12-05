const fs=require('fs'),assert=require('assert');
const base='results/assign6/';
(async()=>{
  // Use the original compiled allocator and memcpy modules for the original tests.
  const glueSource=fs.readFileSync('assign6/program/wasm/wasm-alloc/wasm_alloc.js','utf8');
  const exportNames=[...glueSource.matchAll(/export (?:function|const) (\w+)/g)].map(x=>x[1]);
  const glueCode=glueSource.replace(/import \* as wasm from [^;]+;/,'let wasm;').replace(/export (function|const) /g,'$1 ');
  const glue=new Function(glueCode+'; return {imports:{'+exportNames.join(',')+'},init(value){wasm=value}}')();
  const alloc=(await WebAssembly.instantiate(fs.readFileSync('assign6/program/wasm/wasm-alloc/wasm_alloc_bg.wasm'),{'./wasm_alloc.js':glue.imports})).instance.exports;
  glue.init(alloc);
  const memcpy=(await WebAssembly.instantiate(fs.readFileSync('assign6/program/wasm/src/memcpy.wasm'))).instance.exports;
  const modules=await Promise.all(['basic','concat','funcall'].map(name=>WebAssembly.instantiate(fs.readFileSync(base+name+'.wasm'),{'wasm-alloc':alloc,memcpy})));
  let originals=0;
  for(const test of require('../../assign6/program/wasm/src/tests.js')((name,test)=>{test(modules,memcpy.memory,alloc);originals++}))test();
  // A second allocator checks exact ownership and byte bounds, including empty strings.
  for(let n=0;n<=64;n++){
    const memory=new WebAssembly.Memory({initial:16});const mem=new Uint32Array(memory.buffer);
    let next=1;const live=new Map();
    const alloc={alloc(size){const p=next;next+=Math.max(size,1);live.set(p,size);return p},
      dealloc(p){assert(live.has(p),'double free');live.delete(p)}};
    const memcpy={memory,memcpy(src,dst,len){assert(live.has(src));assert(len<=live.get(src));
      const target=[...live].find(([p,size])=>p<=dst&&dst+len<=p+size);assert(target,'write outside allocation');
      mem.copyWithin(dst,src,src+len)}};
    const {instance}=await WebAssembly.instantiate(fs.readFileSync(base+`nested-${n}.wasm`),{'wasm-alloc':alloc,memcpy});
    const ptr=instance.exports.main();assert.equal(live.size,1);assert.equal(live.get(ptr),n+1);
    assert.equal(String.fromCharCode(...mem.slice(ptr,ptr+n+1)),'a'.repeat(n)+'b');
  }
  const summary={originals,nested_modules:65,allocators:'original wasm and independent checked allocator',private_grader:false};
  fs.writeFileSync(base+'summary.json',JSON.stringify(summary,null,2)+'\n');console.log('PASS',summary);
})().catch(e=>{console.error(e);process.exit(1)});
