import SwiftUI

struct PhotoCreditsView: View {
    private struct Credit: Identifiable {
        var id: String {title}
        let title: String
        let author: String
        let source: String
        let license: String
        let licenseURL: String
    }
    private let credits = [
        Credit(title:"A Rainy Day in a Green Forest",author:"binary Ego · 雨林实拍视频/画面",source:"https://www.pexels.com/video/a-rainy-day-in-a-green-forest-14213660/",license:"Pexels License",licenseURL:"https://www.pexels.com/license/"),
        Credit(title:"Raindrops Flowing on Glass",author:"Phil Desforges · 窗雨实拍视频/画面",source:"https://www.pexels.com/video/raindrops-flowing-on-glass-15161525/",license:"Pexels License",licenseURL:"https://www.pexels.com/license/"),
        Credit(title:"Snow-Covered Pine Branches at Night",author:"Natallia Vlasenko · 雪夜实拍视频/画面",source:"https://www.pexels.com/video/snow-covered-pine-branches-at-night-34941942/",license:"Pexels License",licenseURL:"https://www.pexels.com/license/"),
        Credit(title:"The moonlight sea",author:"Damien.Vallélian · 夜海",source:"https://commons.wikimedia.org/wiki/File:The_moonlight_sea.jpg",license:"CC BY 4.0",licenseURL:"https://creativecommons.org/licenses/by/4.0/"),
        Credit(title:"Forest stream water",author:"Daniil Silantev · 溪流",source:"https://commons.wikimedia.org/wiki/File:Forest_stream_water_(Unsplash).jpg",license:"CC0 1.0",licenseURL:"https://creativecommons.org/publicdomain/zero/1.0/"),
        Credit(title:"Close up on Fire in Fireplace",author:"marshall krasser · 壁炉实拍视频/画面",source:"https://www.pexels.com/video/close-up-on-fire-in-fireplace-10482174/",license:"Pexels License",licenseURL:"https://www.pexels.com/license/")
    ]
    var body: some View {
        List {
            Section("摄影背景") {
                Text("背景均取自真实摄影，进行裁切、色彩和光影调校。雨林、窗雨、雪夜和壁炉采用真实实拍视频，均为无音轨循环，也提供匹配的摄影帧和实时天气；夜海和溪流保留摄影底图加实时光影。图片离线使用，原作者不代表认可静屿。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Section {
                ForEach(credits) { c in
                    VStack(alignment:.leading,spacing:6) {
                        Text(c.title).font(.subheadline.weight(.medium))
                        Text(c.author).font(.caption).foregroundStyle(.secondary)
                        HStack {
                            if let url=URL(string:c.source) {Link("原始素材",destination:url)}
                            Spacer()
                            if let url=URL(string:c.licenseURL) {Link(c.license,destination:url)}
                        }.font(.caption)
                    }.padding(.vertical,3)
                }
            } header: { Text("作者与许可") } footer: {
                Text("视频为应用整合背景，不作为原始素材分发；原作者不代表认可静屿。")
            }
        }.navigationTitle("摄影背景来源").navigationBarTitleDisplayMode(.inline)
    }
}
