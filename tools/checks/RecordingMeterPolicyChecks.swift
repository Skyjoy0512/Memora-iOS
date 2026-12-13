import Foundation

@main
struct RecordingMeterPolicyChecks {
  static func main() {
    precondition(RecordingMeterPolicy.isActive(isShowingDetails: false, sceneActive: true),
                 "the compact recording card did not keep the meter active")
    precondition(!RecordingMeterPolicy.isActive(isShowingDetails: true, sceneActive: true),
                 "the notes editor kept reading the microphone")
    precondition(!RecordingMeterPolicy.isActive(isShowingDetails: false, sceneActive: false),
                 "a background scene kept reading the microphone")
    precondition(!RecordingMeterPolicy.isActive(isShowingDetails: true, sceneActive: false))
    print("RecordingMeterPolicyChecks: passed (compact card active, notes/background inactive)")
  }
}
