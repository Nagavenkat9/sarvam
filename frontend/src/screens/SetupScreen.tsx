import { useState } from 'react'
import { VoiceRecorder } from '../components/VoiceRecorder'
import { samples, inr } from '../mocks/demo'
import type { Sample, Transaction } from '../types/demo'

type Props = { sample: Sample | null; targets: Transaction[]; onChoose: (s: Sample) => void; onTargets: (t: Transaction[]) => void; onStart: () => void }
export function SetupScreen({sample,targets,onChoose,onTargets,onStart}: Props) {
  const [fileNote,setFileNote]=useState('')
  const [language,setLanguage]=useState('English')
  const [persona,setPersona]=useState('Future You')
  const [tone,setTone]=useState('Playful')
  const [confirmed,setConfirmed]=useState(false)
  const [rows,setRows]=useState<Transaction[]>(sample?.transactions ?? [])
  function inspect(file?:File) {
    if(!file)return
    if(!/\.(pdf|png|jpe?g)$/i.test(file.name) || !['application/pdf','image/png','image/jpeg',''].includes(file.type)){setFileNote('Choose a PDF, PNG or JPG file.');return}
    if(!file.size || file.size>5*1024*1024){setFileNote('Choose a nonempty file up to 5 MB (local preview limit).');return}
    setFileNote('File format and size accepted. No file was read or uploaded. Live extraction is not connected; choose a synthetic sample to continue.')
  }
  function edit(id:string, patch:Partial<Transaction>){
    const updated=rows.map(r=>r.id===id?{...r,...patch}:r)
    setRows(updated);onTargets(updated.filter(r=>targets.some(t=>t.id===r.id)));setConfirmed(false)
  }
  const valid=targets.length>0 && targets.every(t=>t.merchant.trim() && Number.isSafeInteger(t.amountPaise) && t.amountPaise>0 && t.amountPaise<=100000000 && /^\d{4}-\d{2}-\d{2}$/.test(t.date))
  return <>
    <p className="eyebrow">01 / THE PREPARATION</p><h1>Meet your future.</h1>
    <p className="hero-description">Set up your fictional call. This local prototype never sends bank files or voice data.</p>
    <div className="setup-grid"><div className="demo-panel setup-stack statement-panel">
      <h2>01 · Your statement</h2>
      <label className="upload-zone" onDragOver={e=>e.preventDefault()} onDrop={e=>{e.preventDefault();inspect(e.dataTransfer.files[0])}}>
        <strong>Drop a statement or browse files</strong><small>PDF, PNG, JPG · up to 5 MB · validation preview only</small>
        <input type="file" accept=".pdf,.png,.jpg,.jpeg" onChange={e=>{inspect(e.target.files?.[0]);e.target.value=''}} />
      </label>
      {fileNote&&<p className="demo-notice" role="status">{fileNote}</p>}
      <p>Or select a fictional sample</p>
      <div className="sample-grid">{samples.map(s=><button key={s.id} className="sample-card" aria-pressed={sample?.id===s.id} onClick={()=>{onChoose(s);setRows(s.transactions.map(t=>({...t})));setConfirmed(false)}}><strong>{s.label}</strong><span>{s.description}</span></button>)}</div>
      {sample&&<><h2>Review and correct sample records</h2>{rows.map(t=><div className="edit-row" key={t.id}>
        <label className="include-row"><input type="checkbox" checked={targets.some(x=>x.id===t.id)} onChange={e=>{onTargets(e.target.checked?rows.filter(x=>x.id===t.id||targets.some(y=>y.id===x.id)):targets.filter(x=>x.id!==t.id));setConfirmed(false)}}/> Include transaction</label>
        <label>Merchant<input value={t.merchant} maxLength={80} onChange={e=>edit(t.id,{merchant:e.target.value})}/></label>
        <label>Amount (₹)<input type="number" min="0.01" max="1000000" step="0.01" value={t.amountPaise/100} onChange={e=>edit(t.id,{amountPaise:Math.round(Number(e.target.value)*100)})}/></label>
        <label>Date<input type="date" value={t.date} onChange={e=>edit(t.id,{date:e.target.value})}/></label>
      </div>)}<p>Selected total: {inr(targets.reduce((n,t)=>n+t.amountPaise,0))}</p><label className="include-row"><input type="checkbox" checked={confirmed} onChange={e=>setConfirmed(e.target.checked)}/> I reviewed these fictional records.</label></>}
    </div>
    <div className="preference-stack"><div className="demo-panel setup-stack"><h2>02 · Language preference</h2><div className="choice-row" role="group" aria-label="Language preference">{['English','Telugu','Hindi','Hinglish','Tamil'].map(l=><button className="secondary-button" key={l} aria-pressed={language===l} onClick={()=>setLanguage(l)}>{l}</button>)}</div><p className="quiet-note">Preference preview only. The current scripted demo uses English. All language preferences require live testing.</p></div>
    <div className="demo-panel setup-stack"><h2>03 · Voice preference</h2><div className="choice-row" role="group" aria-label="Voice preference">{['Future You','CA Uncle','Disappointed Dad'].map(p=><button className="secondary-button" key={p} aria-pressed={persona===p} onClick={()=>setPersona(p)}>{p}</button>)}</div><p className="quiet-note">Preset preference only; personal voice cloning is not connected. Cloning remains disabled until provider consent and deletion requirements are verified.</p><VoiceRecorder /></div>
    <div className="demo-panel setup-stack"><h2>04 · Conversation tone</h2><div className="choice-row" role="group" aria-label="Tone preference">{['Gentle','Playful'].map(t=><button key={t} className="secondary-button" aria-pressed={tone===t} onClick={()=>setTone(t)}>{t}</button>)}</div><p className="quiet-note">Tone selection previews future settings; scripted responses remain unchanged.</p></div>
    </div></div><div className="setup-bottom"><button className="primary-button" disabled={!confirmed||!valid} onClick={onStart}>Expect call from 2027</button>
    <p className="quiet-note">Review and confirm at least one valid sample transaction to continue.</p></div>
  </>
}
