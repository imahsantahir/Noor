import WidgetKit
import SwiftUI

struct PrayerSlot: Identifiable {
    let id = UUID()
    let name: String
    let digits: String
    let period: String
    let isNext: Bool
}

struct NoorEntry: TimelineEntry {
    let date: Date
    let nextPrayerName: String
    let nextPrayerDigits: String
    let nextPrayerPeriod: String
    let nextPrayerTargetDate: Date
    let hijriDate: String
    let gregorianDate: String
    let locationText: String
    let slots: [PrayerSlot]
    let isTomorrow: Bool
}

struct AladhanResponse: Decodable {
    let data: AladhanData
}
struct AladhanData: Decodable {
    let timings: [String: String]
    let date: AladhanDate
}
struct AladhanDate: Decodable {
    let hijri: AladhanHijri
}
struct AladhanHijri: Decodable {
    let day: String
    let year: String
    let month: AladhanHijriMonth
}
struct AladhanHijriMonth: Decodable {
    let en: String
}

// MARK: - Timeline Provider
struct NoorProvider: TimelineProvider {
    private let suiteName = "group.com.noor.ibadah"

    func placeholder(in context: Context) -> NoorEntry {
        Self.makeFallbackEntry(for: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (NoorEntry) -> Void) {
        if context.isPreview {
            completion(Self.makeFallbackEntry(for: Date()))
            return
        }
        buildTimelineEntries { entries in
            completion(entries.first ?? Self.makeFallbackEntry(for: Date()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NoorEntry>) -> Void) {
        buildTimelineEntries { entries in
            let finalEntries = entries.isEmpty ? [Self.makeFallbackEntry(for: Date())] : entries
            let refreshDate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
            completion(Timeline(entries: finalEntries, policy: .after(refreshDate)))
        }
    }

    private func buildTimelineEntries(completion: @escaping ([NoorEntry]) -> Void) {
        let now = Date()
        let defaults = UserDefaults(suiteName: suiteName)

        // Read the user's EXACT selection saved from the Noor app (no forced Shafi'i label)
        let savedCity = defaults?.string(forKey: "city")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedCountry = defaults?.string(forKey: "country")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedLabel = defaults?.string(forKey: "label")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedMethod = defaults?.object(forKey: "method") as? Int
        let savedSchool = defaults?.object(forKey: "school") as? Int
        let savedFiqhLabel = defaults?.string(forKey: "fiqhLabel")?.trimmingCharacters(in: .whitespacesAndNewlines)

        let city = (savedCity?.isEmpty == false) ? savedCity! : "Doha"
        let country = (savedCountry?.isEmpty == false) ? savedCountry! : "Qatar"
        let method = savedMethod ?? 10
        let school = savedSchool ?? 0

        // Display Fiqh label only from the app's actual saved selection
        let baseLoc = (savedLabel?.isEmpty == false) ? savedLabel! : "\(city), \(country)"
        let locationDisplay: String
        if let fl = savedFiqhLabel, !fl.isEmpty {
            locationDisplay = "\(baseLoc) · \(fl)"
        } else if savedSchool != nil {
            locationDisplay = "\(baseLoc) · \(school == 1 ? "Hanafi" : "Standard")"
        } else {
            locationDisplay = baseLoc
        }

        let df = DateFormatter()
        df.dateFormat = "dd-MM-yyyy"
        let dateStr = df.string(from: now)

        let cityEnc = city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Doha"
        let countryEnc = country.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Qatar"
        let urlStr = "https://api.aladhan.com/v1/timingsByCity/\(dateStr)?city=\(cityEnc)&country=\(countryEnc)&method=\(method)&school=\(school)"

        guard let url = URL(string: urlStr) else {
            completion([Self.makeFallbackEntry(for: now)])
            return
        }

        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let decoded = try? JSONDecoder().decode(AladhanResponse.self, from: data) else {
                completion([Self.makeFallbackEntry(for: now)])
                return
            }

            let t = decoded.data.timings
            let hj = decoded.data.date.hijri
            let hijriStr = "\(hj.day) \(hj.month.en) \(hj.year) AH"

            let gregFmt = DateFormatter()
            gregFmt.dateFormat = "EEE, d MMM yyyy"
            let gregStr = gregFmt.string(from: now)

            let rawList: [(String, String)] = [
                ("Fajr", Self.cleanTime(t["Fajr"] ?? "05:00")),
                ("Dhuhr", Self.cleanTime(t["Dhuhr"] ?? "11:45")),
                ("Asr", Self.cleanTime(t["Asr"] ?? "14:45")),
                ("Maghrib", Self.cleanTime(t["Maghrib"] ?? "16:55")),
                ("Isha", Self.cleanTime(t["Isha"] ?? "18:25"))
            ]

            let cal = Calendar.current
            func makeDate(for hhmm: String, addDays: Int = 0) -> Date {
                let parts = hhmm.split(separator: ":").compactMap { Int($0) }
                let h = parts.count > 0 ? parts[0] : 0
                let m = parts.count > 1 ? parts[1] : 0
                let base = cal.date(byAdding: .day, value: addDays, to: now) ?? now
                return cal.date(bySettingHour: h, minute: m, second: 0, of: base) ?? base
            }

            // Build an entry for NOW plus one right at each upcoming prayer start today
            var triggerDates: [Date] = [now]
            for item in rawList {
                let dt = makeDate(for: item.1)
                if dt > now { triggerDates.append(dt) }
            }

            var timelineEntries: [NoorEntry] = []
            for entryDate in triggerDates {
                var nextIdx = -1
                for (i, item) in rawList.enumerated() {
                    if makeDate(for: item.1) > entryDate {
                        nextIdx = i
                        break
                    }
                }
                let isTomorrow = (nextIdx == -1)
                if isTomorrow { nextIdx = 0 }

                let targetDate = makeDate(for: rawList[nextIdx].1, addDays: isTomorrow ? 1 : 0)
                let nextSplit = Self.split12Hour(rawList[nextIdx].1)

                let slots = rawList.enumerated().map { idx, item -> PrayerSlot in
                    let sp = Self.split12Hour(item.1)
                    return PrayerSlot(
                        name: item.0,
                        digits: sp.digits,
                        period: sp.period,
                        isNext: (!isTomorrow && idx == nextIdx)
                    )
                }

                timelineEntries.append(NoorEntry(
                    date: entryDate,
                    nextPrayerName: rawList[nextIdx].0,
                    nextPrayerDigits: nextSplit.digits,
                    nextPrayerPeriod: nextSplit.period,
                    nextPrayerTargetDate: targetDate,
                    hijriDate: hijriStr,
                    gregorianDate: gregStr,
                    locationText: locationDisplay,
                    slots: slots,
                    isTomorrow: isTomorrow
                ))
            }

            completion(timelineEntries)
        }.resume()
    }

    static func cleanTime(_ raw: String) -> String {
        raw.components(separatedBy: " ").first ?? raw
    }

    static func split12Hour(_ hhmm: String) -> (digits: String, period: String) {
        let p = hhmm.split(separator: ":").compactMap { Int($0) }
        guard p.count == 2 else { return (hhmm, "") }
        let period = p[0] >= 12 ? "PM" : "AM"
        let h12 = p[0] % 12 == 0 ? 12 : p[0] % 12
        return (String(format: "%d:%02d", h12, p[1]), period)
    }

    static func makeFallbackEntry(for now: Date) -> NoorEntry {
        let gregFmt = DateFormatter()
        gregFmt.dateFormat = "EEE, d MMM yyyy"
        return NoorEntry(
            date: now,
            nextPrayerName: "Asr",
            nextPrayerDigits: "2:45",
            nextPrayerPeriod: "PM",
            nextPrayerTargetDate: now.addingTimeInterval(4320),
            hijriDate: "12 Rajab 1448 AH",
            gregorianDate: gregFmt.string(from: now),
            locationText: "Open Noor to sync location",
            slots: [
                PrayerSlot(name: "Fajr", digits: "4:53", period: "AM", isNext: false),
                PrayerSlot(name: "Dhuhr", digits: "11:33", period: "AM", isNext: false),
                PrayerSlot(name: "Asr", digits: "2:45", period: "PM", isNext: true),
                PrayerSlot(name: "Maghrib", digits: "4:50", period: "PM", isNext: false),
                PrayerSlot(name: "Isha", digits: "6:11", period: "PM", isNext: false)
            ],
            isTomorrow: false
        )
    }
}

// MARK: - Professional Emerald & Gold SwiftUI Widget View
struct NoorWidgetView: View {
    var entry: NoorEntry

    private let gold = Color(red: 0.984, green: 0.749, blue: 0.141)
    private let softGold = Color(red: 0.992, green: 0.902, blue: 0.541)
    private let mint = Color(red: 0.655, green: 0.953, blue: 0.816)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.016, green: 0.224, blue: 0.153),
                    Color(red: 0.024, green: 0.373, blue: 0.275),
                    Color(red: 0.039, green: 0.482, blue: 0.361)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 8) {
                // Header: Upcoming Prayer Time + TRUE LIVE Ticking Countdown
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.isTomorrow ? "\(entry.nextPrayerName.uppercased()) · TOMORROW" : "NEXT · \(entry.nextPrayerName.uppercased())")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.6)
                            .foregroundColor(softGold)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(entry.nextPrayerDigits)
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.white)
                            Text(entry.nextPrayerPeriod)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(softGold)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("REMAINING")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.7)
                            .foregroundColor(mint)
                        // Native iOS live ticking countdown (updates every second with 0 battery drain!)
                        Text(entry.nextPrayerTargetDate, style: .timer)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(softGold)
                            .multilineTextAlignment(.trailing)
                    }
                }

                // Clean 5-Prayer Horizontal Strip (Professional Stacked Typography)
                HStack(spacing: 5) {
                    ForEach(entry.slots) { slot in
                        VStack(spacing: 2) {
                            Text(slot.name)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(slot.isNext ? softGold : mint)
                            Text(slot.digits)
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.white)
                            Text(slot.period)
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundColor(slot.isNext ? softGold.opacity(0.9) : Color.white.opacity(0.68))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(slot.isNext ? gold.opacity(0.24) : Color.white.opacity(0.09))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .stroke(slot.isNext ? gold.opacity(0.8) : Color.white.opacity(0.14), lineWidth: slot.isNext ? 1 : 0.5)
                        )
                        .cornerRadius(9)
                    }
                }

                // Footer: Hijri Date + Gregorian Date + Location
                HStack(alignment: .center, spacing: 7) {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(gold)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(entry.hijriDate)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Text("•")
                                .font(.system(size: 9))
                                .foregroundColor(gold.opacity(0.7))
                            Text(entry.gregorianDate)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(Color.white.opacity(0.88))
                                .lineLimit(1)
                        }
                        Text(entry.locationText)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(mint)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
}

@main
struct NoorPrayerWidget: Widget {
    let kind: String = "NoorPrayerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NoorProvider()) { entry in
            NoorWidgetView(entry: entry)
        }
        .configurationDisplayName("Noor Prayer Times")
        .description("Live Adhan countdown, daily prayer times, Hijri & Gregorian dates.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
