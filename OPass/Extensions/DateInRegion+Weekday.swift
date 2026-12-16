//
//  DateInRegion+Weekday.swift
//  OPass
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import SwiftDate
import SwiftUI

extension DateInRegion {
    /// Abbreviated name of the weekday, e.g. `SUN`.
    var weekdayName: LocalizedStringKey {
        let names: [LocalizedStringKey] = ["SUN", "MON", "TUE", "WEN", "THR", "FRI", "SAT"]
        return names[weekday - 1]
    }
}
