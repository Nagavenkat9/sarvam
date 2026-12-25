import { useState } from 'react'
import { samples, inr, question, feedback, summarize } from '../mocks/demo'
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
  const [budget,setBudget]=useState('')
  const [reduction,setReduction]=useState(25)
  const [habit,setHabit]=useState('Pause before optional purchases')
  const active=targets[round]
  const totals=summarize(answers)
  const monthlyPaise=Math.min(100000000,Math.max(0,Math.round((Number(budget)||0)*100)))
  const savings=Math.round(monthlyPaise*reduction/100)
  function choose(s:Sample){setSample(s);setTargets([...s.transactions]);setAnswers([]);setRound(0);setNotice('')}
  function advance(skip=false){
    if(!active)return
    if(!skip){setAnswers(old=>[...old,{transaction:active,classification,text:text.trim()}]);setNotice(feedback(classification))}
    else setNotice('Transaction skipped.')
    setText('');setClassification('uncertain')
    if(round+1>=targets.length)setStage('result');else setRound(round+1)
  }
  return <section className="setup demo-flow">
    <button className="back-button" onClick={onBack}>← Exit preview</button>
    <p className="eyebrow">LOCAL DEMO · SCRIPTED TEXT · NO AI OR AUDIO</p>
    {stage==='setup' && <>
      <h1>Every rupee tells a story.</h1><p className="hero-description">Choose synthetic data. Select the transactions you want to discuss. Nothing is sent to a server.</p>
      <div className="sample-grid">{samples.map(s=><button key={s.id} className="sample-card" aria-pressed={sample?.id===s.id} onClick={()=>choose(s)}><strong>{s.label}</strong><span>{s.description}</span><span>Fictional sample</span></button>)}</div>
      {sample && <div className="demo-panel"><h2>Review sample transactions</h2>{sample.transactions.map(t=><label className="demo-row" key={t.id}><input type="checkbox" checked={targets.some(x=>x.id===t.id)} onChange={e=>setTargets(old=>e.target.checked?sample.transactions.filter(x=>x.id===t.id||old.some(y=>y.id===x.id)):old.filter(x=>x.id!==t.id))}/><span>{t.merchant}<small>{t.date}</small></span><strong>{inr(t.amountPaise)}</strong></label>)}<button className="primary-button" disabled={!targets.length} onClick={()=>setStage('ringing')}>Expect call from 2027</button></div>}
    </>}
    {stage==='ringing' && <div className="demo-call"><p className="eyebrow">INCOMING CALL</p><div className="demo-orb" aria-hidden="true">☎</div><h1>Future You</h1><p>Fictional call from December 2027</p><div className="demo-actions"><button className="primary-button answer" onClick={()=>setStage('call')}>Answer</button><button className="secondary-button" onClick={()=>setStage('setup')}>Decline</button></div></div>}
    {stage==='call' && active && <><p className="eyebrow">ROUND {round+1} / {targets.length}</p><h1>Defend your spending.</h1>{notice&&<p role="status" className="demo-notice">{notice}</p>}<div className="demo-panel"><div className="demo-row"><span>{active.merchant}<small>{active.date} · synthetic record</small></span><strong>{inr(active.amountPaise)}</strong></div><p className="demo-question">{question(active)}</p><label htmlFor="excuse">Your explanation (optional)</label><textarea id="excuse" value={text} onChange={e=>setText(e.target.value)} maxLength={500} placeholder="Tell future you why…"/><label htmlFor="classification">Excuse-O-Meter · your own classification</label><select id="classification" value={classification} onChange={e=>setClassification(e.target.value as Classification)}>{classifications.map(c=><option key={c} value={c}>{c}</option>)}</select><p className="quiet-note">This is your selection, not an AI judgment or psychological score.</p><div className="demo-actions"><button className="primary-button" onClick={()=>advance()}>Confirm & continue</button><button className="secondary-button" onClick={()=>advance(true)}>Skip</button><button className="secondary-button" onClick={()=>setStage('result')}>End call</button></div></div></>}
    {stage==='result' && <><h1>Rewrite your 2027.</h1>{notice&&<p role="status" className="demo-notice">{notice}</p>}<div className="demo-panel demo-receipt"><p className="eyebrow">FINANCIAL AUTOPSY · SAMPLE ONLY</p><div className="demo-row"><span>Reviewed transactions</span><strong>{totals.reviewed}</strong></div><div className="demo-row"><span>Confirmed discretionary incl. impulse</span><strong>{inr(totals.discretionary)}</strong></div><div className="demo-row"><span>Self-identified impulse</span><strong>{inr(totals.impulse)}</strong></div></div><div className="demo-panel"><h2>Two possible futures</h2><label htmlFor="budget">Assumed monthly discretionary budget (₹)</label><input id="budget" type="number" min="0" max="1000000" step="1" value={budget} onChange={e=>setBudget(e.target.value)} placeholder="Enter your own estimate"/><label htmlFor="reduction">Reduce spending by {reduction}%</label><input id="reduction" type="range" min="0" max="100" step="5" value={reduction} onChange={e=>setReduction(Number(e.target.value))}/><div className="demo-metrics"><div><small>Monthly savings</small><strong>{inr(savings)}</strong></div><div><small>12-month savings</small><strong>{inr(savings*12)}</strong></div><div><small>New monthly cap</small><strong>{inr(monthlyPaise-savings)}</strong></div></div><p className="quiet-note">Hypothetical, constant monthly budget; no investment returns. Sample spending is not assumed to represent a month.</p><label htmlFor="habit">Future-self promise</label><input id="habit" value={habit} maxLength={120} onChange={e=>setHabit(e.target.value)}/><div className="demo-actions"><button className="primary-button" onClick={()=>{setSample(null);setTargets([]);setAnswers([]);setRound(0);setText('');setNotice('');setClassification('uncertain');setBudget('');setReduction(25);setHabit('Pause before optional purchases');setStage('setup')}}>Try another sample</button></div></div></>}
  </section>
}
