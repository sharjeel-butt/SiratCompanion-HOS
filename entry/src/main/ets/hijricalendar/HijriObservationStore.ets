import { HijriMonthStartOverride } from './HijriObservationModels'
import { STORAGE_KEY_HIJRI_OBS_MON_STARTS } from '../core/common/StorageKeys'
import { WidgetHelper } from '../widgets/WidgetHelper'
import { PreferencesHelper } from '../core/util/PreferencesHelper'

export class HijriObservationStore {
  private static initialized: boolean = false

  private static ensureInitialized(): void {
    if (HijriObservationStore.initialized) {
      return
    } // GSKV is the authoritative persistent store. Do not register this key
    // with PersistentStorage because its cached XML value can overwrite a
    // value just restored from the Android backup.
    if (AppStorage.get<string>(STORAGE_KEY_HIJRI_OBS_MON_STARTS) === undefined) {
      AppStorage.setOrCreate(STORAGE_KEY_HIJRI_OBS_MON_STARTS, '[]')
    }
    HijriObservationStore.initialized = true
  }

  static getAll(): HijriMonthStartOverride[] {
    HijriObservationStore.ensureInitialized()
    const json = AppStorage.get<string>(STORAGE_KEY_HIJRI_OBS_MON_STARTS) ?? '[]'
    try {
      const parsed = JSON.parse(json) as HijriMonthStartOverride[]
      if (!Array.isArray(parsed)) {
        return []
      }
      return parsed.filter((item: HijriMonthStartOverride): boolean => item.hijriYear > 0 && item.hijriMonth >= 1 &&
        item.hijriMonth <= 12 && HijriObservationStore.isIsoDate(item.gregorianStart))
        .sort((a: HijriMonthStartOverride, b: HijriMonthStartOverride): number => a.hijriYear !== b.hijriYear ?
          a.hijriYear - b.hijriYear : a.hijriMonth - b.hijriMonth)
    } catch (e) {
      return []
    }
  }

  static save(item: HijriMonthStartOverride): void {
    const all = HijriObservationStore.getAll()
    const out: HijriMonthStartOverride[] = []
    let replaced = false
    for (const existing of all) {
      if (existing.hijriYear === item.hijriYear && existing.hijriMonth === item.hijriMonth) {
        out.push(item);
        replaced = true
      } else {
        out.push(existing)
      }
    }
    if (!replaced) {
      out.push(item)
    }
    out.sort((a: HijriMonthStartOverride, b: HijriMonthStartOverride): number => a.hijriYear !== b.hijriYear ?
      a.hijriYear - b.hijriYear : a.hijriMonth - b.hijriMonth)
    HijriObservationStore.write(out)
  }

  static remove(hijriYear: number, hijriMonth: number): void {
    const filtered = HijriObservationStore.getAll()
      .filter(
        (item: HijriMonthStartOverride): boolean => item.hijriYear !== hijriYear || item.hijriMonth !== hijriMonth)
    HijriObservationStore.write(filtered)
  }

  static clear(): void {
    HijriObservationStore.write([])
  }

  private static write(items: HijriMonthStartOverride[]): void {
    HijriObservationStore.ensureInitialized()
    const json = JSON.stringify(items)
    AppStorage.setOrCreate(STORAGE_KEY_HIJRI_OBS_MON_STARTS, json)
    const version = AppStorage.get<number>('hijri_observation_version') ?? 0
    AppStorage.setOrCreate('hijri_observation_version', version + 1)
    const context = PreferencesHelper.getContext()
    if (context === null) {
      WidgetHelper.refreshAllDebounced()
      return
    }
    PreferencesHelper.setHijriObservationString(context, STORAGE_KEY_HIJRI_OBS_MON_STARTS, json)
      .then((): void => WidgetHelper.refreshAllDebounced())
      .catch((): void => WidgetHelper.refreshAllDebounced())
  }

  private static isIsoDate(value: string): boolean {
    return /^\d{4}-\d{2}-\d{2}$/.test(value)
  }
}
