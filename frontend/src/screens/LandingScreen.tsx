import { ArrowRight, Phone, ShieldCheck, Wallet } from 'lucide-react'
export function LandingScreen({ onStart }: { onStart: () => void }) {
  return (
    <section className="hero-grid">
      <div className="hero-copy">
        <p className="eyebrow">THE CALL YOU DIDN'T EXPECT · 2027</p>
        <h1>Your future self<br />is <em>calling.</em></h1>
        <p className="hero-description">What would tomorrow's you say about today's spending? Face your transactions, defend your choices, and rewrite your financial future.</p>
        <button className="primary-button" onClick={onStart}>Explore the experience <ArrowRight size={19} aria-hidden="true" /></button>
        <p className="quiet-note"><ShieldCheck size={17} aria-hidden="true" /> Preview only. No bank data or AI calls are sent.</p>
      </div>
      <div className="phone-stage">
        <div className="phone">
          <div className="phone-top"><span>DEC 2027</span><span>● ● ●</span></div>
          <p className="incoming">INCOMING CALL</p>
          <div className="avatar"><Wallet size={44} strokeWidth={1.4} aria-hidden="true" /></div>
          <h2>Future You</h2><p className="phone-subtitle">Your spending has a story.</p>
          <div className="wave" aria-hidden="true">{[12,22,39,25,48,62,34,19,42,27,12].map((h,i) => <i key={i} style={{height: h}} />)}</div>
          <div className="phone-answer"><Phone size={26} aria-hidden="true" /></div>
          <span className="phone-caption">A fictional call preview</span>
        </div>
      </div>
    </section>
  )
}
