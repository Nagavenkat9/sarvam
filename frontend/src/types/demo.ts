export type Classification = 'essential' | 'planned' | 'uncertain' | 'discretionary' | 'impulse'
export type Transaction = { id: string; merchant: string; amountPaise: number; date: string; classification: Classification }
export type Sample = { id: string; label: string; description: string; transactions: Transaction[] }
export type Answer = { transaction: Transaction; classification: Classification; text: string }
export const classifications: Classification[] = ['essential', 'planned', 'uncertain', 'discretionary', 'impulse']
