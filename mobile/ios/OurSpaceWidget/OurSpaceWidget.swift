import SwiftUI
import WidgetKit

private let appGroup = "group.com.ourspace.mobile"
private let latestPhotoFile = "latest-photo.jpg"
private let latestNoteFile = "latest-note.txt"

struct PhotoEntry: TimelineEntry {
  let date: Date
  let image: UIImage?
  let note: String
}

struct PhotoProvider: TimelineProvider {
  func placeholder(in context: Context) -> PhotoEntry {
    PhotoEntry(date: Date(), image: nil, note: "")
  }

  func getSnapshot(in context: Context, completion: @escaping (PhotoEntry) -> Void) {
    completion(PhotoEntry(date: Date(), image: loadPhoto(), note: loadNote()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PhotoEntry>) -> Void) {
    let entry = PhotoEntry(date: Date(), image: loadPhoto(), note: loadNote())
    completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
  }

  private func loadPhoto() -> UIImage? {
    guard let container = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: appGroup
    ) else { return nil }
    return UIImage(contentsOfFile: container.appendingPathComponent(latestPhotoFile).path)
  }

  private func loadNote() -> String {
    guard let container = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: appGroup
    ) else { return "" }
    let url = container.appendingPathComponent(latestNoteFile)
    guard let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return text.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

struct OurSpaceWidgetView: View {
  let entry: PhotoEntry

  private var content: some View {
    ZStack(alignment: .bottom) {
      if let image = entry.image {
        Image(uiImage: image).resizable().scaledToFill()
      } else {
        VStack(spacing: 8) {
          Image(systemName: "heart.fill").foregroundStyle(Color(red: 0.78, green: 0.31, blue: 0.44))
          Text("Chưa có ảnh chung").font(.caption).foregroundStyle(.secondary)
        }
      }
      if !entry.note.isEmpty {
        Text(entry.note)
          .font(.caption.weight(.semibold))
          .foregroundStyle(.white)
          .lineLimit(2)
          .multilineTextAlignment(.center)
          .padding(.horizontal, 8)
          .padding(.vertical, 6)
          .frame(maxWidth: .infinity)
          .background(Color.black.opacity(0.45))
      }
    }
  }

  var body: some View {
    if #available(iOSApplicationExtension 17.0, *) {
      content.containerBackground(for: .widget) {
        Color(red: 0.99, green: 0.91, blue: 0.93)
      }
    } else {
      content.background(Color(red: 0.99, green: 0.91, blue: 0.93))
    }
  }
}

struct OurSpaceWidget: Widget {
  let kind = "OurSpaceWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: PhotoProvider()) { entry in
      OurSpaceWidgetView(entry: entry)
    }
    .configurationDisplayName("OurSpace")
    .description("Khoảnh khắc mới nhất của hai bạn.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

@main
struct OurSpaceWidgetBundle: WidgetBundle {
  var body: some Widget { OurSpaceWidget() }
}
