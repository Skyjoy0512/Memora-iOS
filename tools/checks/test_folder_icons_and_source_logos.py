"""Folder icon and source logo presentation contracts."""
from pathlib import Path
import json
import unittest

APP = Path(__file__).resolve().parents[2] / "App"


def read_app(name):
    path = APP / name
    value = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(APP.glob(path.stem + "+*.swift")):
            value += "\n" + extra.read_text()
    return value
ASSETS = APP / "Assets.xcassets"


class FolderIconsAndSourceLogoChecks(unittest.TestCase):
    def test_eighteen_template_folder_icons_are_shipped(self):
        folder = ASSETS / "FolderIcons"
        names = [
            "folder.folder", "folder.smartphone", "folder.handshake", "folder.flask-conical",
            "folder.megaphone", "folder.briefcase", "folder.rocket", "folder.graduation-cap",
            "folder.lightbulb", "folder.chart-column", "folder.globe", "folder.heart",
            "folder.palette", "folder.scale", "folder.wrench", "folder.coffee",
            "folder.map-pin", "folder.book-open",
        ]
        imagesets = sorted(p.name for p in folder.iterdir() if p.suffix == ".imageset")
        self.assertEqual(imagesets, sorted(name + ".imageset" for name in names))
        for name in names:
            contents = json.loads((folder / (name + ".imageset") / "Contents.json").read_text())
            self.assertEqual(contents["properties"]["template-rendering-intent"], "template")
            self.assertEqual({image["scale"] for image in contents["images"]}, {"1x", "2x", "3x"})
        icon = (APP / "FolderIcon.swift").read_text()
        for name in names:
            self.assertIn(f'"{name}"', icon)
        self.assertIn("FolderIcon(rawValue: stored) ?? .folder", icon)
        self.assertIn("var accessibilityName: String", icon)
        tile = (APP / "FolderIconTile.swift").read_text()
        for contract in ("MemoraFolderGlyph(symbol: icon.rawValue", ".memoraTone(tone", "MemoraPalette.selection"):
            self.assertIn(contract, tile)

    def test_folder_icon_choice_is_available_when_creating_and_from_more(self):
        create = (APP / "FolderCreationSheet.swift").read_text()
        self.assertIn("FolderIconPicker(selection: $symbol)", create)
        self.assertIn("symbol: symbol.rawValue", create)
        self.assertIn("@State private var symbol: FolderIcon = .folder", create)
        space = read_app("SpaceDetailView.swift")
        self.assertIn('Button("色と図柄を変更", icon: .paintpalette)', space)
        self.assertIn("FolderIconPickerSheet(space: folder)", space)
        sheet = (APP / "FolderIconPickerSheet.swift").read_text()
        self.assertIn("model.setFolderSymbol(space.id, symbol: icon.rawValue)", sheet)
        folders = (APP / "MemoraModel+Folders.swift").read_text()
        self.assertIn("func setFolderSymbol(_ id: UUID, symbol: String) -> Bool", folders)
        self.assertIn("func addFolder(name: String, parentID: UUID?, symbol: String = FolderIcon.folder.rawValue,", folders)
        model = (APP / "MemoraSpace.swift").read_text()
        self.assertIn("var symbol: String", model)
        self.assertNotIn("var color", model)
        self.assertNotIn("var coverStyle: Int? = nil", model.replace(
            "/// Legacy stored field kept so older folder documents and backups decode\n"
            "  /// without change. Covers are no longer displayed or edited in the app.\n"
            "  var coverStyle: Int? = nil", ""))
        for file in ("LibraryFolderCard.swift", "LibraryFolderRow.swift", "FolderWorkspaceHeader.swift"):
            source = (APP / file).read_text()
            self.assertRegex(source, r"FolderIconTile\(symbol:|MemoraFolderGlyph\(symbol:")
            self.assertRegex(source, r"\.accessibilityHidden\(true\)|MemoraFolderGlyph\(symbol:")
        glyph = (APP.parent / "Shared/MemoraFolderGlyphs.swift").read_text()
        self.assertIn(".accessibilityHidden(true)", glyph)
        row = (APP / "LibraryFolderRow.swift").read_text()
        self.assertIn("FolderIconTile(symbol: folder.symbol, tileSize: 44, iconSize: 26, tone: tone)\n        .accessibilityHidden(true)", row)
        for contract in ("var parts = [folder.name, summary.countSummary]", "if let updateLabel",
                         'parts.append(updateLabel)', 'parts.append("ピン留め")',
                         'parts.joined(separator: "、")'):
            self.assertIn(contract, row)

    def test_official_source_logos_are_original_assets(self):
        for name in ("service.youtube", "service.github", "service.notion", "service.figma"):
            contents = json.loads((ASSETS / (name + ".imageset") / "Contents.json").read_text())
            self.assertEqual(contents["properties"]["template-rendering-intent"], "original", name)
        self.assertTrue((ASSETS / "service.youtube.imageset" / "yt_icon_red_digital.png").exists())
        self.assertTrue((ASSETS / "service.figma.imageset" / "figma-icon.svg").exists())
        self.assertTrue((ASSETS / "service.github.imageset" / "GitHub_Invertocat_Black.svg").exists())
        self.assertTrue((ASSETS / "service.notion.imageset" / "notion.png").exists())

    def test_source_service_uses_kind_or_host_never_title(self):
        service = (APP / "ProjectSourceService.swift").read_text()
        self.assertIn("isYouTubeKind: Bool", service)
        self.assertIn("normalizedHost(originalURL)", service)
        resolver = service[service.index("static func resolve"):service.index("static func normalizedHost")]
        self.assertNotIn("title", resolver)
        for domain in ("youtube.com", "youtu.be", "github.com", "notion.so", "notion.site", "notion.com", "figma.com"):
            self.assertIn(f'"{domain}"', service)
        self.assertIn('host == $0 || host.hasSuffix("." + $0)', service)
        presentation = (APP / "ProjectSource+Presentation.swift").read_text()
        self.assertIn("ProjectSourceService.resolve(isYouTubeKind: kind == .youtube, originalURL: originalURL)", presentation)
        thumbnail = (APP / "ProjectSourceThumbnail.swift").read_text()
        for contract in ("thumbnailReference == nil", "let serviceAssetName",
                         ".renderingMode(.original)", "serviceAssetName = source.service?.assetName",
                         "thumbnailReference = source.thumbnailReference"):
            self.assertIn(contract, thumbnail)
        self.assertNotIn(".foregroundStyle", thumbnail[thumbnail.index("let serviceAssetName"):thumbnail.index("} else {")])
        self.assertIn("ProjectSourceThumbnail(source: source", (APP / "ProjectSourceDetailView.swift").read_text())
        self.assertIn("ProjectSourceThumbnail(source: source", (APP / "LibraryFileRow.swift").read_text())
        self.assertIn("ProjectSourceThumbnail(source: source", (APP / "ProjectSourceRow.swift").read_text())
        overview = (APP / "FolderOverviewContent.swift").read_text()
        self.assertNotIn("ProjectSourceThumbnail", overview)
        self.assertIn("serviceAssetName: value.service?.assetName", (APP / "MemoraModel+FolderOverview.swift").read_text())
        entry = (APP / "LibraryEntry.swift").read_text()
        self.assertIn("case .meeting(let value): value.source.icon", entry)
        meeting_source = (APP / "MeetingSource.swift").read_text()
        for contract in ("case .recording: .waveform", "case .importFile: .waveform",
                         "case .call: .phoneFill"):
            self.assertIn(contract, meeting_source)
        self.assertNotIn("case .importFile: .squareAndArrowDown", meeting_source)
        picker = (APP / "ProjectFilePickerSheet.swift").read_text()
        self.assertIn("icon: meeting.source.icon", picker)

    def test_license_and_docs_record_thesvg_and_official_logos(self):
        license_file = APP / "Resources" / "thesvg-ui-LICENSE.txt"
        self.assertTrue(license_file.exists())
        self.assertIn("CC-BY-4.0", license_file.read_text())
        notice = (APP / "OpenSourceNotice.swift").read_text()
        self.assertIn("Icons by thesvg (https://thesvg.org), CC BY 4.0", notice)
        self.assertIn("Rasterised to 28 pt template PNG", notice)
        self.assertIn("thesvg-ui-LICENSE.txt", notice)
        third_party = (APP.parent / "docs" / "THIRD_PARTY.md").read_text()
        self.assertIn("@thesvg/ui", third_party)
        self.assertIn("2026-12-23", third_party)
        logos = (APP.parent / "docs" / "CONNECTOR_LOGOS.md").read_text()
        for contract in ("YouTube Brand Resources", "Figma Brand Assets", "2026-12-23", "youtube.com.example.com"):
            self.assertIn(contract, logos)


if __name__ == "__main__":
    unittest.main()
