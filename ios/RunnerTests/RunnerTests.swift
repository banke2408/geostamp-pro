import Foundation
import Testing

struct RunnerTests {
  @Test func usageDescriptionsArePresent() {
    for key in ["NSCameraUsageDescription", "NSPhotoLibraryAddUsageDescription",
                "NSPhotoLibraryUsageDescription", "NSFaceIDUsageDescription",
                "NSLocationWhenInUseUsageDescription", "NSMicrophoneUsageDescription"] {
      let description = Bundle.main.object(forInfoDictionaryKey: key) as? String
      #expect(description?.isEmpty == false)
    }
  }

  @Test func noBackgroundLocationOrAudio() {
    let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []
    #expect(!modes.contains("location"))
    #expect(!modes.contains("audio"))
    #expect(Bundle.main.object(forInfoDictionaryKey: "NSLocationAlwaysAndWhenInUseUsageDescription") == nil)
  }
}
