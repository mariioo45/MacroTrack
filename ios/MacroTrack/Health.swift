import Foundation
import HealthKit

/// Lectura de Apple Salud. Si la app se instala sin el permiso de HealthKit,
/// todas las funciones devuelven un error y la app sigue funcionando sin Salud.
enum Health {
    static let store = HKHealthStore()

    static func requestAuth(_ done: @escaping (Bool, String?) -> Void) {
        guard HKHealthStore.isHealthDataAvailable() else {
            done(false, "Apple Salud no está disponible en este dispositivo.")
            return
        }
        var types = Set<HKObjectType>()
        let ids: [HKQuantityTypeIdentifier] = [.stepCount, .activeEnergyBurned, .basalEnergyBurned, .bodyMass, .heartRate]
        for id in ids {
            if let t = HKObjectType.quantityType(forIdentifier: id) { types.insert(t) }
        }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
        types.insert(HKObjectType.workoutType())
        store.requestAuthorization(toShare: nil, read: types) { ok, err in
            if let err = err {
                done(false, "Esta instalación no tiene permiso de Salud (\(err.localizedDescription)). Instala MacroTrack-Salud.ipa.")
            } else {
                done(ok, nil)
            }
        }
    }

    /// Comprueba si la firma con la que se instaló la app incluye el permiso de HealthKit.
    /// AltServer/AltStore lo guarda en embedded.mobileprovision dentro de la app.
    static func diagnose() -> [String: Any] {
        var r: [String: Any] = ["available": HKHealthStore.isHealthDataAvailable()]
        if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: url) {
            r["profile"] = true
            r["profileHK"] = data.range(of: Data("com.apple.developer.healthkit".utf8)) != nil
        } else {
            r["profile"] = false
        }
        return r
    }

    private final class Box {
        private let lock = NSLock()
        private(set) var dict: [String: Any] = [:]
        func set(_ key: String, _ value: Any) { lock.lock(); dict[key] = value; lock.unlock() }
    }

    static func readDay(_ dateStr: String, _ done: @escaping ([String: Any]) -> Void) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        guard let start = f.date(from: dateStr),
              let end = Calendar.current.date(byAdding: .day, value: 1, to: start) else {
            done(["error": "Fecha no válida"])
            return
        }
        let box = Box()
        box.set("date", dateStr)
        let group = DispatchGroup()
        let dayPred = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)

        func sum(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ key: String) {
            guard let type = HKQuantityType.quantityType(forIdentifier: id) else { return }
            group.enter()
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: dayPred, options: .cumulativeSum) { _, stats, _ in
                if let v = stats?.sumQuantity()?.doubleValue(for: unit) { box.set(key, v) }
                group.leave()
            }
            store.execute(q)
        }
        sum(.stepCount, .count(), "steps")
        sum(.activeEnergyBurned, .kilocalorie(), "active")
        sum(.basalEnergyBurned, .kilocalorie(), "basal")

        // Peso: primer registro del día
        if let wType = HKQuantityType.quantityType(forIdentifier: .bodyMass) {
            group.enter()
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let q = HKSampleQuery(sampleType: wType, predicate: dayPred, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                if let s = samples?.first as? HKQuantitySample {
                    box.set("weight", s.quantity.doubleValue(for: .gramUnit(with: .kilo)))
                }
                group.leave()
            }
            store.execute(q)
        }

        // Sueño: noche anterior (18:00 del día previo a 14:00), uniendo intervalos para no duplicar fuentes
        if let sType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
           let s0 = Calendar.current.date(byAdding: .hour, value: -6, to: start),
           let s1 = Calendar.current.date(byAdding: .hour, value: 14, to: start) {
            group.enter()
            let pred = HKQuery.predicateForSamples(withStart: s0, end: s1, options: [])
            let q = HKSampleQuery(sampleType: sType, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                var asleep: [(Date, Date)] = []
                var inBed: [(Date, Date)] = []
                for case let c as HKCategorySample in samples ?? [] {
                    if c.value == HKCategoryValueSleepAnalysis.inBed.rawValue {
                        inBed.append((c.startDate, c.endDate))
                    } else if c.value != HKCategoryValueSleepAnalysis.awake.rawValue {
                        asleep.append((c.startDate, c.endDate))
                    }
                }
                let slept = Health.merged(asleep)
                let total = slept > 0 ? slept : Health.merged(inBed)
                if total > 0 { box.set("sleep", total / 3600) }
                group.leave()
            }
            store.execute(q)
        }

        // Entrenamientos del día
        group.enter()
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let wq = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: dayPred, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
            var list: [[String: Any]] = []
            let isoF = ISO8601DateFormatter()
            for case let w as HKWorkout in samples ?? [] {
                let kind: String
                switch w.workoutActivityType {
                case .running: kind = "run"
                case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining, .crossTraining: kind = "strength"
                default: kind = "other"
                }
                var item: [String: Any] = ["type": kind, "min": w.duration / 60, "start": isoF.string(from: w.startDate)]
                if let km = w.totalDistance?.doubleValue(for: .meterUnit(with: .kilo)) { item["km"] = km }
                if let kcal = w.totalEnergyBurned?.doubleValue(for: .kilocalorie()) { item["kcal"] = kcal }
                list.append(item)
            }
            box.set("workouts", list)
            group.leave()
        }
        store.execute(wq)

        group.notify(queue: .main) { done(box.dict) }
    }

    /// Suma la duración de intervalos solapados sin contarlos dos veces.
    static func merged(_ intervals: [(Date, Date)]) -> TimeInterval {
        let sorted = intervals.sorted { $0.0 < $1.0 }
        var total: TimeInterval = 0
        var curStart: Date?
        var curEnd: Date?
        for (s, e) in sorted {
            if let ce = curEnd, s <= ce {
                if e > ce { curEnd = e }
            } else {
                if let cs = curStart, let ce = curEnd { total += ce.timeIntervalSince(cs) }
                curStart = s
                curEnd = e
            }
        }
        if let cs = curStart, let ce = curEnd { total += ce.timeIntervalSince(cs) }
        return total
    }
}
