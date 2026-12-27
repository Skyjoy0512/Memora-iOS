import SwiftUI

struct OpenSourceLicensesView: View {
  var body: some View {
    MemoraForm {
      Section {
        ForEach(OpenSourceNotice.all) { notice in
          MemoraMenuLink(dividerLeadingInset: 0) {
            ScrollView {
              VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
                Text(notice.name)
                  .font(MemoraTypography.sectionHeading)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text("\(notice.version) · \(notice.license)")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                Text(notice.copyright)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
                if let url = URL(string: notice.url) {
                  Link("配布元を開く", destination: url)
                }
                Text(notice.text)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .textSelection(.enabled)
              }
              .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
              .padding(MemoraSpacing.screen)
              .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(MemoraPalette.background)
            .navigationTitle(notice.name)
            .navigationBarTitleDisplayMode(.inline)
          } label: {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(notice.name)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("\(notice.version) · \(notice.license)")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
          }
          .memoraEnter()
        }
      }
    }
    .navigationTitle("オープンソースライセンス")
    .navigationBarTitleDisplayMode(.inline)
    .memoraScreenEntrance()
    .accessibilityIdentifier("settings.openSourceLicenses")
    .memoraBackButton()
  }
}
