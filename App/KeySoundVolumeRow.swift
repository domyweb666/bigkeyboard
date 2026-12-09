import SwiftUI

/// 設定頁「按鍵聲」底下的「按鍵聲音量」滑桿（KeySoundVolume，存在 App Group）。
/// 拉的時候一格播一下，放開時再播一下，聽得到停在哪個大小
struct KeySoundVolumeRow: View {
    @Binding var volume: Double
    let style: KeySoundStyle

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            HStack(spacing: Gap.s3) {
                Image(systemName: "speaker.wave.1")
                    .font(.body)
                    .foregroundStyle(Brand.theme.accent)
                    .frame(width: Gap.s6)
                    .accessibilityHidden(true)
                Text("按鍵聲音量")
                    .font(Typo.body.font)
                    .foregroundStyle(Ink.textPrimary)
            }
            HStack(spacing: Gap.s2) {
                Image(systemName: "speaker.fill")
                    .font(.footnote)
                    .foregroundStyle(Ink.textTertiary)
                    .accessibilityHidden(true)
                Slider(value: $volume, in: KeySoundVolume.range, step: KeySoundVolume.step) { editing in
                    if !editing {
                        KeySoundPreview.tick(style, force: true)
                    }
                }
                .tint(Brand.theme.accent)
                .accessibilityLabel("按鍵聲音量")
                Image(systemName: "speaker.wave.3.fill")
                    .font(.footnote)
                    .foregroundStyle(Ink.textTertiary)
                    .accessibilityHidden(true)
            }
            // 跟上面的字對齊：讓出圖示那一欄和間距
            .padding(.leading, Gap.s6 + Gap.s3)
        }
        .padding(.vertical, Gap.s2)
        .onChange(of: volume) {
            KeySoundPreview.tick(style)
        }
    }
}
