import { useState } from 'react'
import { ArrowLeft, Check, FileText } from 'lucide-react'
const samples = [
  { id: 'hostel', name: '2 AM Hostel UPI', description: 'Late-night orders and everyday convenience.' },
  { id: 'weekend', name: 'Weekend Impulse Spender', description: 'Weekend outings and spontaneous purchases.' },
] as const
export function SetupPreview({ onBack }: { onBack: () => void }) {
  const [selected, setSelected] = useState<string | null>(null)
  return (
    <section className="setup">
      <button className="back-button" onClick={onBack}><ArrowLeft size={18} aria-hidden="true" /> Back</button>
      <p className="eyebrow">STEP 01 · SETUP PREVIEW</p>
      <h1>Every rupee tells a story.</h1>
      <p className="hero-description">Choose a sample scenario to explore the interface. Statement parsing and voice interactions will be implemented in later phases.</p>
      <div className="sample-grid" role="group" aria-label="Choose a sample scenario">
        {samples.map(sample => <button key={sample.id} className="sample-card" aria-pressed={selected === sample.id} onClick={() => setSelected(sample.id)}><FileText size={25} aria-hidden="true" /><strong>{sample.name}</strong><span>{sample.description}</span>{selected === sample.id && <span className="selected"><Check size={16} aria-hidden="true" /> Selected</span>}</button>)}
      </div>
      <p className="quiet-note" role="status">{selected ? 'Scenario selected. Call functionality is not connected yet.' : 'No real financial information is required for this preview.'}</p>
    </section>
  )
}
