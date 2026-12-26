import Foundation
import MuninnCore

/// The episode boundary — the one piece of math everything else rests on
/// (design §2, §9). Pure, deterministic, and tested: give it sightings and a
/// config, get back days of episodes. No store, no clock, no UI.
///
/// The rule, stated once: within a single calendar day, walk the sightings
/// oldest to newest and keep extending the current episode while the next
/// sighting is within `gap` of the previous one *and* the episode has not yet
/// spanned `maxSpan`. Otherwise start a new episode. A one-sighting episode is
/// a stray.
///
/// Days are the outer grouping (the diary has a page per day), so a run that
/// crosses midnight is split at midnight — a new day is a new page.
public enum EpisodeGrouping {

    /// Groups entries into days, newest day first; within a day, episodes
    /// newest first; within an episode, entries oldest first.
    ///
    /// `hasOlder` says the log goes on before the oldest entry here. The oldest
    /// run may then be cut short, so its episodes are marked partial.
    public static func days(
        from entries: [LedgerEntry],
        config: EpisodeConfig = .default,
        calendar: Calendar = .current,
        now: Date = Date(),
        hasOlder: Bool = false
    ) -> [LedgerDay] {
        let byDay = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.capturedAt) }
        let oldestDay = byDay.keys.min()
        return byDay.keys.sorted(by: >).map { day in
            let dayEntries = byDay[day] ?? []
            var eps = episodes(from: dayEntries, config: config, calendar: calendar)
            if hasOlder, day == oldestDay { markPartial(&eps, config: config, calendar: calendar) }
            return LedgerDay(
                date: day,
                heading: LedgerText.heading(for: day, calendar: calendar, now: now),
                episodes: eps.sorted { $0.start > $1.start }  // newest episode at the top of the page
            )
        }
    }

    /// Splits one set of sightings into episodes, oldest first. Callers usually
    /// pass a single day's entries (see `days`), but the function itself makes
    /// no day assumption, so it is easy to test on arbitrary timestamps.
    public static func episodes(
        from entries: [LedgerEntry],
        config: EpisodeConfig = .default,
        calendar: Calendar = .current
    ) -> [Episode] {
        let sorted = entries.sorted { ($0.capturedAt, $0.id) < ($1.capturedAt, $1.id) }
        guard !sorted.isEmpty else { return [] }

        var runs: [[LedgerEntry]] = []
        var current: [LedgerEntry] = [sorted[0]]

        for entry in sorted.dropFirst() {
            let sinceLast = entry.capturedAt.timeIntervalSince(current[current.count - 1].capturedAt)
            let sinceStart = entry.capturedAt.timeIntervalSince(current[0].capturedAt)
            if sinceLast > config.gap || sinceStart > config.maxSpan {
                runs.append(current)
                current = [entry]
            } else {
                current.append(entry)
            }
        }
        runs.append(current)

        return runs.map { episode(from: $0, calendar: calendar) }
    }

    private static func episode(from entries: [LedgerEntry], calendar: Calendar, isPartial: Bool = false) -> Episode {
        let apps = distinctApps(entries)
        return Episode(
            entries: entries, apps: apps,
            header: header(for: entries, apps: apps, calendar: calendar, isPartial: isPartial), isPartial: isPartial)
    }

    /// Marks the oldest episode, and those joined to it without a silence:
    /// `maxSpan` cuts are counted from the run's start, so older entries can
    /// move them.
    private static func markPartial(_ episodes: inout [Episode], config: EpisodeConfig, calendar: Calendar) {
        for i in episodes.indices {
            if i > 0, episodes[i].start.timeIntervalSince(episodes[i - 1].end) > config.gap { return }
            episodes[i] = episode(from: episodes[i].entries, calendar: calendar, isPartial: true)
        }
    }

    /// Distinct app names in order of first appearance; unknown apps dropped.
    static func distinctApps(_ entries: [LedgerEntry]) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for case let name? in entries.map(\.app) where seen.insert(name).inserted {
            ordered.append(name)
        }
        return ordered
    }

    /// The never-generated episode header (§2):
    /// `14:01–14:19 · Safari, Xcode, Terminal · 7 seen`. You recognise an
    /// episode by its apps and its hour.
    /// A partial one leaves its start open: `…–14:19 · Safari · 3+ seen`.
    static func header(for entries: [LedgerEntry], apps: [String], calendar: Calendar, isPartial: Bool = false) -> String {
        guard let first = entries.first, let last = entries.last else { return "" }
        let start = LedgerText.hm(first.capturedAt, calendar: calendar)
        let end = LedgerText.hm(last.capturedAt, calendar: calendar)
        let span = isPartial ? "…–\(end)" : entries.count == 1 ? start : "\(start)–\(end)"
        let count = "\(entries.count)\(isPartial ? "+" : "") seen"
        return apps.isEmpty ? "\(span) · \(count)" : "\(span) · \(apps.joined(separator: ", ")) · \(count)"
    }
}
