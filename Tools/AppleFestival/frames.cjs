const {scene}=require('./scene.cjs')
const sharp=require('sharp')
const {once}=require('node:events')
const {spawn}=require('node:child_process')
const path=require('node:path')
const [width='1440',rate='60',...points]=process.argv.slice(2)
const W=Number(width),H=W*5/4, fps=Number(rate), movie=!points.length
const times=movie?Array.from({length:6*fps},(_,i)=>i/fps):points.map(Number)
const job=process.env.JOB
const wash=spawn(path.join(job,'wash'),[W,H,...(movie?[]:['proof'])],{stdio:['pipe','pipe','inherit']})
sharp.cache(false)
sharp.concurrency(2)
const raster=t=>sharp(Buffer.from(scene(t,2*W))).ensureAlpha().raw().toBuffer()
async function expose(){
  const queue=[]
  for(let i=0; i<times.length; i++) {
    while(queue.length<3 && i+queue.length<times.length) queue.push(raster(times[i+queue.length]))
    const ready=await queue.shift()
    if(!wash.stdin.write(ready))await once(wash.stdin,'drain')
    if(movie&&i%fps===0)console.error(`frame ${i} / ${times.length}`)
  }
  wash.stdin.end()
}
async function proof(){
  let frame=Buffer.alloc(W*H*3),i=0,offset=0
  for await(const chunk of wash.stdout){
    let start=0
    while(start<chunk.length){
      let n=chunk.copy(frame,offset,start)
      start+=n;offset+=n
      if(offset===frame.length){
        await sharp(frame,{raw:{width:W,height:H,channels:3}}).png().toFile(path.join(job,'frame-'+times[i++]+'.png'))
        offset=0
      }
    }
  }
  if(i!==times.length||offset!==0)throw Error('Short render')
}
if(movie)wash.stdout.pipe(process.stdout)
Promise.all([expose(),movie?null:proof(),once(wash,'close')]).then(([, , [status]])=>{
  if(status!==0) process.exitCode=1
}).catch(e=>{ console.error(e); process.exit(1) })

