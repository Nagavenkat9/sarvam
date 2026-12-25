import { useState } from 'react'
import { LandingScreen } from './screens/LandingScreen'
import { SetupPreview } from './screens/SetupPreview'
import './App.css'

export default function App() {
  const [screen, setScreen] = useState<'landing' | 'setup'>('landing')
  return (
    <div className="app-frame">
      <header className="site-header">
        <button className="wordmark" onClick={() => setScreen('landing')} aria-label="BrokeYou home">broke<span>you.</span></button>
        <span className="mode-label"><span aria-hidden="true" /> Prototype · Mock mode</span>
      </header>
      <main>{screen === 'landing' ? <LandingScreen onStart={() => setScreen('setup')} /> : <SetupPreview onBack={() => setScreen('landing')} />}</main>
      <footer className="site-footer"><span>Made for the Sarvam AI hackathon</span><span>Fictional future. Real spending habits.</span></footer>
    </div>
  )
}
