export interface HijriMonthStartOverride {
  hijriYear: number
  hijriMonth: number
  gregorianStart: string // YYYY-MM-DD, local civil date
  authority: string
  region: string
  announcedAt: number
  status: 'confirmed' | 'manual'
}
