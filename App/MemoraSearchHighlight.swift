import SwiftUI
import UIKit

/// Marks the search terms in a result while leaving the surrounding text intact.
/// UIKit finds the ranges so width- and case-insensitive Japanese matching stays
/// identical to the search itself.
enum MemoraSearchHighlight {
  static func text(_ source: String, query: String) -> Text {
    let attributed = attributed(source, query: query)
    return Text(attributed)
  }

  static func attributed(_ source: String, query: String) -> AttributedString {
    let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
    guard !terms.isEmpty, !source.isEmpty else { return AttributedString(source) }
    let ns = source as NSString
    let options: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
    var result = AttributedString()
    var cursor = 0
    while cursor < ns.length {
      var earliest = NSRange(location: NSNotFound, length: 0)
      for term in terms {
        let search = NSRange(location: cursor, length: ns.length - cursor)
        let found = ns.range(of: term, options: options, range: search)
        guard found.location != NSNotFound else { continue }
        if earliest.location == NSNotFound || found.location < earliest.location {
          earliest = found
        }
      }
      guard earliest.location != NSNotFound else {
        result += AttributedString(ns.substring(from: cursor))
        break
      }
      if earliest.location > cursor {
        result += AttributedString(ns.substring(with: NSRange(location: cursor, length: earliest.location - cursor)))
      }
      var match = AttributedString(ns.substring(with: earliest))
      match.backgroundColor = MemoraPalette.selection
      result += match
      cursor = earliest.location + earliest.length
    }
    return result
  }
}
