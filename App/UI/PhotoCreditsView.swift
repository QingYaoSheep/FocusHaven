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
        Credit(title:"Clear glass with water dews",author:"Juairiaa · 窗雨",source:"https://commons.wikimedia.org/wiki/File:Clear_glass_with_water_dews.jpg",license:"CC BY 4.0",licenseURL:"https://creativecommons.org/licenses/by/4.0/"),
        Credit(title:"Snowy forest in Vuosaari",author:"JIP · 雪夜",source:"https://commons.wikimedia.org/wiki/File:Snowy_forest_in_Vuosaari.jpg",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"The moonlight sea",author:"Damien.Vallélian · 夜海",source:"https://commons.wikimedia.org/wiki/File:The_moonlight_sea.jpg",license:"CC BY 4.0",licenseURL:"https://creativecommons.org/licenses/by/4.0/"),
        Credit(title:"Forest stream water",author:"Daniil Silantev · 溪流",source:"https://commons.wikimedia.org/wiki/File:Forest_stream_water_(Unsplash).jpg",license:"CC0 1.0",licenseURL:"https://creativecommons.org/publicdomain/zero/1.0/"),
        Credit(title:"Campfire Flames",author:"Free Nature Stock · 壁炉",source:"https://commons.wikimedia.org/wiki/File:Campfire_Flames.jpg",license:"CC0 1.0",licenseURL:"https://creativecommons.org/publicdomain/zero/1.0/")
    ]
    var body: some View {
        List {
            Section("摄影背景") {
                Text("背景均取自真实摄影，进行裁切、色彩和光影调校。雨林采用真实无直射阳光的动态雨天视频，可切换静音帧底图+实时天气；其它场景为摄影底图加实时光影效果。图片离线使用，原作者不代表认可静屿。")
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
                Text("雪夜经过处理的两张图片仍以 CC BY-SA 4.0 分发；其他应用代码及独立素材不受该图片许可约束。")
            }
        }.navigationTitle("摄影背景来源").navigationBarTitleDisplayMode(.inline)
    }
}
