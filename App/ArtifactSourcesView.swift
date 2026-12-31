import SwiftUI

struct ArtifactSourcesView: View {
  @Environment(MemoraModel.self) private var model
  var provenance: ArtifactProvenance?
  var meetingIDs: [UUID] = []
  var projectFileIDs: [UUID] = []
  var legacyWorkspaceID: String?
  var showsTitle = true
  @State private var selectedSource: ArtifactSourceRow?

  var body: some View {
    let rows = model.artifactSourceRows(provenance: provenance, meetingIDs: meetingIDs,
      projectFileIDs: projectFileIDs, legacyWorkspaceID: legacyWorkspaceID)
    let isUnavailable = model.isRestoring || model.isStoreProtected || model.currentTeamID != nil
      || (provenance?.workspaceID ?? legacyWorkspaceID) != model.currentTeamID || !(provenance?.isValid ?? true)
    if !rows.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        if showsTitle {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text("もとになったノート")
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
            Text("\(rows.count)件")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .memoraCount(rows.count)
            Spacer(minLength: 0)
          }
        }
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            ArtifactSourceLink(row: row) { selectedSource = row }
              .padding(.horizontal, MemoraSpacing.lg)
            if index < rows.count - 1 {
              MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
            }
          }
        }
        .padding(.vertical, MemoraSpacing.xs)
        .background(MemoraPalette.card,
                    in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        if let date = provenance?.capturedAt {
          Text("参照日時: " + date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: "ja_JP")))).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }
        Text(provenance?.isComplete == true
          ? "もとにした情報です。大事なところは、元のノートでも確かめてください。"
          : "もとにした情報の一部です。大事なところは、元のノートでも確かめてください。")
          .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .sheet(item: $selectedSource) { row in
        ArtifactSourceDetailView(target: row.target, workspaceID: provenance?.workspaceID ?? legacyWorkspaceID)
      }
    } else if (provenance != nil && isUnavailable) || !meetingIDs.isEmpty || !projectFileIDs.isEmpty {
      Text("現在のワークスペースで出典を確認できません。")
        .font(.footnote).foregroundStyle(.secondary)
    }
  }
}
