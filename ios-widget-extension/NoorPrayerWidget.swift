// NoorPrayerWidget.swift — Optional iOS Home Screen WidgetKit Extension
// Matches Noor's original Emerald & Gold theme (not the reference image).
// To activate on your iPhone Home Screen, add a Widget Extension target in Xcode
// signed with your Apple Developer account & share prayer times via App Groups.

import WidgetKit
import SwiftUI

struct PrayerTimeEntry: TimelineEntry {
    let date: Date
    let nextPrayer: String
    let nextTime: String
    let remainingText: String
    let hijriDate: String
    let locationText: String
    let times: [(name: String, time: String, isNext: Bool)]
}

struct NoorWidgetView: View {
    var entry: PrayerTimeEntry

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.016, green: 0.224, blue: 0.153),
                         Color(red: 0.024, green: 0.373, blue: 0.275),
                         Color(red: 0.039, green: 0.482, blue: 0.361)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.nextPrayer)
                            .font(.subheadline.bold())
                            .foregroundColor(Color(red: 0.984, green: 0.749, blue: 0.141))
                        Text(entry.nextTime)
                            .font(.title2.weight(.heavy))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Remaining")
                            .font(.caption2.bold())
                            .foregroundColor(Color.white.opacity(0.75))
                        Text(entry.remainingText)
                            .font(.headline.bold())
                            .foregroundColor(Color(red: 0.992, green: 0.902, blue: 0.541))
                    }
                }

                HStack(spacing: 4) {
                    ForEach(entry.times, id: \.name) { item in
                        VStack(spacing: 2) {
                            Text(item.name)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(item.isNext ? Color(red: 0.992, green: 0.902, blue: 0.541) : Color.white.opacity(0.85))
                            Text(item.time)
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(item.isNext ? Color(red: 0.984, green: 0.749, blue: 0.141).opacity(0.25) : Color.white.opacity(0.10))
                        .cornerRadius(8)
                    }
                }

                Divider().background(Color.white.opacity(0.2))

                HStack(spacing: 8) {
                    Image(systemName: "moon.stars.fill")
                        .foregroundColor(Color(red: 0.984, green: 0.749, blue: 0.141))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.hijriDate)
                            .font(.caption2.bold())
                            .foregroundColor(.white)
                        Text(entry.locationText)
                            .font(.caption2)
                            .foregroundColor(Color.white.opacity(0.8))
                    }
                }
            }
            .padding(14)
        }
    }
}
