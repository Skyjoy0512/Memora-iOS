import Foundation

@main
struct DailyFlowChecks {
  static func main() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    let noon = calendar.date(from: DateComponents(year: 2027, month: 1, day: 6, hour: 12))!
    let start = noon.addingTimeInterval(3600)
    // Before a meeting
    precondition(DailyNotice.beforeMeeting(title: "製品会議", start: start, openQuestions: [], ownTasks: 0, isLocked: false, now: noon) == nil)
    let one = DailyNotice.beforeMeeting(title: "製品会議", start: start, openQuestions: ["予算"], ownTasks: 1, isLocked: false, now: noon)!
    precondition(one.title == "13:00 製品会議" && one.body == "前回は「予算」が決まっていません。自分の宿題は1つ残っています。")
    precondition(one.fireDate == start.addingTimeInterval(-600))
    let locked = DailyNotice.beforeMeeting(title: "秘密の会議", start: start, openQuestions: ["買収"], ownTasks: 0, isLocked: true, now: noon)!
    precondition(!(locked.title + locked.body).contains("秘密") && !(locked.title + locked.body).contains("買収"))
    precondition(DailyNotice.beforeMeeting(title: "a", start: noon.addingTimeInterval(300), openQuestions: ["x"], ownTasks: 0, isLocked: false, now: noon) == nil)
    // Evening
    precondition(DailyNotice.evening(meetings: 0, finished: 0, tomorrow: start, minutes: 21 * 60, now: noon, calendar: calendar) == nil)
    let night = DailyNotice.evening(meetings: 3, finished: 2, tomorrow: calendar.date(from: DateComponents(year: 2027, month: 1, day: 7, hour: 10))!,
                                    minutes: 21 * 60, now: noon, calendar: calendar)!
    precondition(night.body == "会議は3つ、終わったタスクは2つ。明日は10:00からです。", night.body)
    precondition(DailyNotice.evening(meetings: 1, finished: 0, tomorrow: nil, minutes: 9 * 60, now: noon, calendar: calendar) == nil)
    // Invited people
    func person(_ name: String) -> Person { Person(id: UUID(), name: name) }
    let people = [person("佐藤"), person("田中"), person("田中 一郎"), person("Suzuki Ken")]
    precondition(SpeakerInvitation.people(invited: ["佐藤 花子", "suzuki ken"], among: people).map(\.name) == ["佐藤", "Suzuki Ken"])
    precondition(SpeakerInvitation.people(invited: ["田中 二郎"], among: people).map(\.name) == ["田中"])
    precondition(SpeakerInvitation.newNames(invited: ["高橋", "高橋さん", "佐藤花子"], among: people) == ["高橋"])
    print("DailyFlowChecks: passed (notices stay quiet, lock hides names, invited people)")
  }
}
