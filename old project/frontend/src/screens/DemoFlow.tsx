import { useState } from 'react'
import { inr, question, feedback } from '../mocks/demo'
import { CallAudio } from '../components/CallAudio'
import { IncomingCall } from '../components/IncomingCall'
import { SetupScreen } from './SetupScreen'
import { ResultsScreen } from './ResultsScreen'
import { classifications } from '../types/demo'
import type { Answer, Classification, Sample, Transaction } from '../types/demo'

type Stage = 'setup' | 'ringing' | 'call' | 'result'
export function DemoFlow({onBack}:{onBack:()=>void}) {
  const [stage,setStage]=useState<Stage>('setup')
  const [sample,setSample]=useState<Sample|null>(null)
  const [targets,setTargets]=useState<Transaction[]>([])
  const [answers,setAnswers]=useState<Answer[]>([])
  const [round,setRound]=useState(0)
  const [classification,setClassification]=useState<Classification>('uncertain')
  const [text,setText]=useState('')
  const [notice,setNotice]=useState('')
  const active=targets[round]
  function choose(s:Sample){setSample(s);setTargets([...s.transactions]);setAnswers([]);setRound(0);setNotice('')}
  function advance(skip=false){
    if(!active)return
    if(!skip){setAnswers(old=>[...old,{transaction:active,classification,text:text.trim()}]);setNotice(feedback(classification))}
    else setNotice('Transaction skipped.')
    setText('');setClassification('uncertain')
    if(round+1>=targets.length)setStage('result');else setRound(round+1)
  }
  return <section className="setup demo-flow">
    <button className="back-button" onClick={onBack}>← Exit experience</button>
    <nav className="step-nav" aria-label="Experience progress">{["01 / Prepare","02 / Conversation","03 / Reflect"].map((label,i)=><span key={label} aria-current={(stage==='setup'?0:stage==='result'?2:1)===i?'step':undefined}>{label}</span>)}</nav>
    {stage==='setup' && <SetupScreen sample={sample} targets={targets} onChoose={choose} onTargets={setTargets} onStart={()=>setStage('ringing')}/>}
    {stage==='ringing' && <IncomingCall onAnswer={()=>setStage('call')} onDecline={()=>{setSample(null);setTargets([]);setStage('setup')}}/>}
    {stage==='call' && active && <><p className="eyebrow">02 / THE CONVERSATION · ROUND {round+1} / {targets.length}</p><h1>Make your case.</h1>{notice&&<p role="status" className="demo-notice">{notice}</p>}<div className="demo-panel"><div className="demo-row"><span>{active.merchant}<small>{active.date} · synthetic record</small></span><strong>{inr(active.amountPaise)}</strong></div><p className="demo-question">{question(active)}</p><CallAudio key={active.id} prompt={question(active)} /><label htmlFor="excuse">Your explanation (optional)</label><textarea id="excuse" value={text} onChange={e=>setText(e.target.value)} maxLength={500} placeholder="Tell future you why…"/><label htmlFor="classification">Excuse-O-Meter · your own classification</label><select id="classification" value={classification} onChange={e=>setClassification(e.target.value as Classification)}>{classifications.map(c=><option key={c} value={c}>{c}</option>)}</select><div className="classification-meter" aria-label="Self-selected spending classification">{classifications.map(c=><span key={c} className={c===classification?'chosen':''}>{c}</span>)}</div><p className="quiet-note">This is your selection, not an AI judgment or psychological score.</p><div className="demo-actions"><button className="primary-button" onClick={()=>advance()}>Confirm & continue</button><button className="secondary-button" onClick={()=>advance(true)}>Skip</button><button className="secondary-button" onClick={()=>setStage('result')}>End call</button></div></div></>}
    {stage==='result' && <ResultsScreen answers={answers} onRestart={()=>{setSample(null);setTargets([]);setAnswers([]);setRound(0);setText('');setNotice('');setClassification('uncertain');setStage('setup')}}/>}
  </section>
}
