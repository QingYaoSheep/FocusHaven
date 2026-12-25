import SwiftUI

struct SoundCreditsView: View {
    private struct Credit: Identifiable {
        var id: String { title }
        let title: String
        let author: String
        let source: String
        let license: String
        let licenseURL: String?
    }
    private let credits = [
        Credit(title: "Light Rain Distant Thunder July 5th 2016", author: "kvgarlic · 雨林 / 窗雨", source: "https://commons.wikimedia.org/wiki/File:Light_Rain_Distant_Thunder_July_5th_2016.wav", license: "CC0 1.0", licenseURL: "https://creativecommons.org/publicdomain/zero/1.0/"),
        Credit(title: "Rain against the window", author: "cori (Cori Samuel) · 窗雨", source: "https://commons.wikimedia.org/wiki/File:Rain_against_the_window.ogg", license: "公共领域", licenseURL: nil),
        Credit(title: "Forest lawn creek", author: "Dsw4 · 溪流", source: "https://commons.wikimedia.org/wiki/File:Forest_lawn_creek.ogg", license: "公共领域", licenseURL: nil),
        Credit(title: "Oceanwavescrushing", author: "Luftrum · 夜海", source: "https://commons.wikimedia.org/wiki/File:Oceanwavescrushing.ogg", license: "CC BY 3.0", licenseURL: "https://creativecommons.org/licenses/by/3.0/"),
        Credit(title: "Howling wind", author: "Tvabutzku1234 · 雪夜", source: "https://commons.wikimedia.org/wiki/File:Howling_wind.ogg", license: "CC0 1.0", licenseURL: "https://creativecommons.org/publicdomain/zero/1.0/"),
        Credit(title: "Campfire sound ambience", author: "Glaneur de sons · 壁炉", source: "https://commons.wikimedia.org/wiki/File:Campfire_sound_ambience.ogg", license: "CC BY 3.0", licenseURL: "https://creativecommons.org/licenses/by/3.0/"),
        Credit(title: "Fire Crackle", author: "Dma62 · 壁炉", source: "https://commons.wikimedia.org/wiki/File:Fire_Crackle.wav", license: "CC0 1.0", licenseURL: "https://creativecommons.org/publicdomain/zero/1.0/")
    ]

    var body: some View {
        List {
            Section("离线无损环境音") {
                Label("48 kHz · Apple Lossless · 六种音景", systemImage: "waveform")
                Text("采用获准使用的真实自然实录，进行截取、低频杂音控制、峰值保护、音量匹配和循环交叉淡化。雪夜叠加原创风声；部分原始录音为单声道或有损格式，无损封装不会恢复缺失细节。所有声音在设备本地播放。").font(.subheadline).foregroundStyle(.secondary)
            }
            Section {
                ForEach(credits) { item in
                    VStack(alignment: .leading, spacing: 7) {
                        Text(item.title).font(.subheadline.weight(.medium))
                        Text(item.author).font(.caption).foregroundStyle(.secondary)
                        HStack {
                            if let url = URL(string: item.source) {
                                Link("原始录音", destination: url)
                            }
                            Spacer()
                            if let license = item.licenseURL, let url = URL(string: license) {
                                Link(item.license, destination: url)
                            } else { Text(item.license).foregroundStyle(.secondary) }
                        }.font(.caption)
                    }.padding(.vertical, 3)
                }
            } header: {
                Text("原始录音与许可")
            } footer: {
                Text("录音经过编辑与混音；原作者不代表认可本应用。")
            }
        }.navigationTitle("声音来源").navigationBarTitleDisplayMode(.inline)
    }
}
