import { useState } from 'react'
import { LandingScreen } from './screens/LandingScreen'
import { DemoFlow } from './screens/DemoFlow'
import './App.css'
export default function App() {
  const [started,setStarted]=useState(false)
  return <div className="app-frame"><header className="site-header"><button className="wordmark" onClick={()=>setStarted(false)} aria-label="BrokeYou home"><span className="brand-mark">B<span>↗</span></span>broke<span>you.</span></button><div className="header-meta"><span className="edition">2027 EDITION</span><span className="mode-label"><span/> Local preview</span></div></header><main>{started?<DemoFlow onBack={()=>setStarted(false)}/>:<LandingScreen onStart={()=>setStarted(true)}/>}</main><footer className="site-footer"><span>© 2026 BrokeYou · Built for the Sarvam AI Hackathon</span><span>Fictional future. Real intentions.</span></footer></div>
}
