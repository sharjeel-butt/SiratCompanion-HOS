import { HijriCalendarEngine } from './HijriCalendarEngine'
import { HijriDate } from './HijriCalendarModels'
import { HijriCalendarType } from './HijriCalendarType'
import { HijriMonthStartOverride } from './HijriObservationModels'
import { HijriObservationStore } from './HijriObservationStore'

interface ResolvedOverride {
  item: HijriMonthStartOverride
  baseStart: Date
  observedStart: Date
  deltaDays: number
}

export class ObservedHijriEngine implements HijriCalendarEngine {
  readonly type: HijriCalendarType
  private readonly base: HijriCalendarEngine

  constructor(base: HijriCalendarEngine) {
    this.base = base
    this.type = base.type
  }

  toHijri(gregorian: Date): HijriDate | null {
    const correction = this.latestForGregorian(gregorian)
    if (correction === null) {
      return this.base.toHijri(gregorian)
    }

    const civilDate = ObservedHijriEngine.midnight(gregorian)

    // A positive delta means the authority starts the new month later
    // than the base engine. Dates in that gap belong to the preceding
    // Hijri month and must become its inserted final day(s), not repeat
    // the base engine's existing day 29.
    if (correction.deltaDays > 0 && civilDate.getTime() < correction.observedStart.getTime()) {
      const previous = ObservedHijriEngine.previousMonth(correction.item.hijriYear, correction.item.hijriMonth)
      const baseLength = this.base.daysInMonth(previous.year, previous.month)
      const gapDay = ObservedHijriEngine.daysBetween(correction.baseStart, civilDate) + 1
      const result: HijriDate = {
        year: previous.year, month: previous.month, day: baseLength + gapDay
      }
      return result
    }

    const shifted = ObservedHijriEngine.addDays(civilDate, -correction.deltaDays)
    return this.base.toHijri(shifted)
  }

  toGregorian(hijri: HijriDate): Date | null {
    const baseDate = this.base.toGregorian(hijri)
    if (baseDate === null) {
      return null
    }
    const correction = this.latestForHijri(hijri)
    return correction === null ? baseDate : ObservedHijriEngine.addDays(baseDate, correction.deltaDays)
  }

  daysInMonth(year: number, month: number): number {
    const current: HijriDate = { year, month, day: 1 }
    const next = ObservedHijriEngine.nextMonth(year, month)
    const currentStart = this.toGregorian(current)
    const nextStart = this.toGregorian(next)
    if (currentStart !== null && nextStart !== null) {
      const length = ObservedHijriEngine.daysBetween(currentStart, nextStart)
      if (length === 29 || length === 30) {
        return length
      }
    }
    return this.base.daysInMonth(year, month)
  }

  isLeapYear(year: number): boolean {
    let total = 0
    for (let month = 1; month <= 12; month++) {
      total += this.daysInMonth(year, month)
    }
    return total === 355
  }

  private resolveAll(): ResolvedOverride[] {
    const out: ResolvedOverride[] = []
    for (const item of HijriObservationStore.getAll()) {
      const baseStart = this.base.toGregorian({ year: item.hijriYear, month: item.hijriMonth, day: 1 })
      const observedStart = ObservedHijriEngine.parseIsoDate(item.gregorianStart)
      if (baseStart === null || observedStart === null) {
        continue
      }
      const deltaDays = ObservedHijriEngine.daysBetween(baseStart, observedStart)
      if (deltaDays < -3 || deltaDays > 3) {
        continue
      }
      out.push({
        item,
        baseStart,
        observedStart,
        deltaDays
      })
    }
    out.sort((a: ResolvedOverride, b: ResolvedOverride): number => a.baseStart.getTime() - b.baseStart.getTime())
    return out
  }

  private latestForGregorian(date: Date): ResolvedOverride | null {
    let found: ResolvedOverride | null = null
    const target = ObservedHijriEngine.midnight(date).getTime()
    for (const item of this.resolveAll()) { // Use the earlier boundary. For a delayed announcement this lets
      // toHijri() synthesize day 30 in the gap. For an early announcement
      // the correction starts on the observed first day.
      const activation = Math.min(item.baseStart.getTime(), item.observedStart.getTime())
      if (activation <= target) {
        found = item
      }
    }
    return found
  }

  private latestForHijri(hijri: HijriDate): ResolvedOverride | null {
    let found: ResolvedOverride | null = null
    const target = hijri.year * 12 + hijri.month
    for (const item of this.resolveAll()) {
      const key = item.item.hijriYear * 12 + item.item.hijriMonth
      if (key <= target) {
        found = item
      } else {
        break
      }
    }
    return found
  }

  private static parseIsoDate(value: string): Date | null {
    const parts = value.split('-')
    if (parts.length !== 3) {
      return null
    }
    const year = parseInt(parts[0], 10)
    const month = parseInt(parts[1], 10)
    const day = parseInt(parts[2], 10)
    const date = new Date(year, month - 1, day)
    date.setHours(0, 0, 0, 0)
    if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) {
      return null
    }
    return date
  }

  private static midnight(date: Date): Date {
    const result = new Date(date.getTime())
    result.setHours(0, 0, 0, 0)
    return result
  }

  private static addDays(date: Date, days: number): Date {
    const result = ObservedHijriEngine.midnight(date)
    result.setDate(result.getDate() + days)
    return result
  }

  private static daysBetween(from: Date, to: Date): number {
    return Math.round(
      (ObservedHijriEngine.midnight(to).getTime() - ObservedHijriEngine.midnight(from).getTime()) / 86400000)
  }

  private static nextMonth(year: number, month: number): HijriDate {
    return month === 12 ? { year: year + 1, month: 1, day: 1 } : { year, month: month + 1, day: 1 }
  }

  private static previousMonth(year: number, month: number): HijriDate {
    return month === 1 ? { year: year - 1, month: 12, day: 1 } : { year, month: month - 1, day: 1 }
  }
}
