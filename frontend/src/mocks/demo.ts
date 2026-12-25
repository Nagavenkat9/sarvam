import type { Sample, Transaction, Classification, Answer } from '../types/demo'
const row = (id: string, merchant: string, amountPaise: number, date: string): Transaction => ({ id, merchant, amountPaise, date, classification: 'uncertain' })
export const samples: Sample[] = [
  {id:'hostel',label:'2 AM Hostel UPI',description:'Late-night orders and everyday convenience.',transactions:[row('h1','Blinkit',84200,'2026-12-18'),row('h2','Swiggy',56000,'2026-12-19'),row('h3','Rapido',18000,'2026-12-20')]},
  {id:'weekend',label:'Weekend Impulse Spender',description:'Weekend outings and spontaneous purchases.',transactions:[row('w1','Movie tickets',76000,'2026-12-19'),row('w2','Cafe',92000,'2026-12-20'),row('w3','Online shopping',149900,'2026-12-20')]},
]
export function question(t: Transaction) { return `You spent ${inr(t.amountPaise)} at ${t.merchant} on ${t.date}. Was that planned, essential, or an impulse?` }
export function inr(paise: number) { return new Intl.NumberFormat('en-IN',{style:'currency',currency:'INR',maximumFractionDigits:2}).format(paise/100) }
export function summarize(answers: Answer[]) { return { reviewed: answers.length, discretionary: answers.filter(a=>a.classification==='discretionary'||a.classification==='impulse').reduce((n,a)=>n+a.transaction.amountPaise,0), impulse: answers.filter(a=>a.classification==='impulse').reduce((n,a)=>n+a.transaction.amountPaise,0) } }
export function feedback(c: Classification) { return c==='impulse'?'You identified an impulse purchase. Consider a small change next time.':c==='uncertain'?'More context is needed. We will not count this as avoidable spending.':c==='discretionary'?'You identified optional spending. You can choose whether to reduce it.':'Your explanation is accepted. This purchase is not counted as impulse spending.' }
