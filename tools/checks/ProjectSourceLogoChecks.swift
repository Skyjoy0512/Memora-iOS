import Foundation

@main
struct ProjectSourceLogoChecks {
  static func main() {
    let cases: [(Bool, String?, ProjectSourceService?)] = [
      (true, nil, .youtube),
      (true, "https://example.com/video", .youtube),
      (false, "https://www.youtube.com/watch?v=abcdefghijk", .youtube),
      (false, "https://youtu.be/abcdefghijk", .youtube),
      (false, "https://youtube.com.example.com/watch?v=abcdefghijk", nil),
      (false, "https://notyoutube.com/watch?v=abcdefghijk", nil),
      (false, "https://github.com/org/repo", .github),
      (false, "https://gist.github.com/org/id", .github),
      (false, "https://github.com.evil.test/org/repo", nil),
      (false, "https://notgithub.com/org/repo", nil),
      (false, "https://www.notion.so/page", .notion),
      (false, "https://team.notion.site/page", .notion),
      (false, "https://notion.com/page", .notion),
      (false, "https://notion.so.evil.test/page", nil),
      (false, "https://www.figma.com/file/abc", .figma),
      (false, "https://community.figma.com/file/abc", .figma),
      (false, "https://figma.com.evil.test/file/abc", nil),
      (false, "https://example.com/github/youtube/notion/figma", nil),
      (false, nil, nil),
      (false, "https://GITHUB.COM./org/repo", .github),
    ]
    for (isYouTube, urlString, expected) in cases {
      let actual = ProjectSourceService.resolve(isYouTubeKind: isYouTube, originalURL: urlString.flatMap(URL.init(string:)))
      precondition(actual == expected, "\(urlString ?? "nil") / youtube=\(isYouTube) resolved to \(String(describing: actual))")
    }
    precondition(ProjectSourceService.youtube.assetName == "service.youtube")
    precondition(ProjectSourceService.github.assetName == "service.github")
    precondition(ProjectSourceService.notion.assetName == "service.notion")
    precondition(ProjectSourceService.figma.assetName == "service.figma")
    print("ProjectSourceLogoChecks: passed (YouTube kind, exact/subdomain hosts for YouTube/GitHub/Notion/Figma, fake-host rejection, unknown stays nil)")
  }
}
