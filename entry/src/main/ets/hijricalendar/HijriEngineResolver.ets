import { HijriCalendarEngine } from './HijriCalendarEngine'
import { UmmAlQuraEngine } from './UmmAlQuraEngine'
import { TabularHijriEngine } from './TabularHijriEngine'
import { HijriCalendarType } from './HijriCalendarType'
import { ObservedHijriEngine } from './ObservedHijriEngine'
import { STORAGE_KEY_HIJRI_CALENDAR_TYPE } from '../core/common/StorageKeys'

export class HijriEngineResolver {
  private static readonly ummAlQuraBase: UmmAlQuraEngine = new UmmAlQuraEngine()
  private static readonly tabularBase: TabularHijriEngine = new TabularHijriEngine()
  private static readonly ummAlQuraObserved: ObservedHijriEngine =
    new ObservedHijriEngine(HijriEngineResolver.ummAlQuraBase)
  private static readonly tabularObserved: ObservedHijriEngine =
    new ObservedHijriEngine(HijriEngineResolver.tabularBase)

  static current(): HijriCalendarEngine {
    const type = AppStorage.get<string>(STORAGE_KEY_HIJRI_CALENDAR_TYPE)
    if (type === HijriCalendarType.TABULAR) {
      return HijriEngineResolver.tabularObserved
    }
    return HijriEngineResolver.ummAlQuraObserved
  }
}
