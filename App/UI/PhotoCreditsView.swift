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
        Credit(title:"Full Moon over Sea Shore",author:"Luz Calor Som · 夜海实拍视频/画面",source:"https://www.pexels.com/video/full-moon-over-sea-shore-12178173/",license:"Pexels License",licenseURL:"https://www.pexels.com/license/"),
        Credit(title:"Serene Forest Stream Flowing over Mossy Rocks",author:"Engin Akyurt · 溪流实拍视频/画面",source:"https://www.pexels.com/video/serene-forest-stream-flowing-over-mossy-rocks-30764222/",license:"Pexels License",licenseURL:"https://www.pexels.com/license/"),
        Credit(title:"Close up on Fire in Fireplace",author:"marshall krasser · 壁炉实拍视频/画面",source:"https://www.pexels.com/video/close-up-on-fire-in-fireplace-10482174/",license:"Pexels License",licenseURL:"https://www.pexels.com/license/"),
        Credit(title:"Raindrops 2 2016-05-17.webm",author:"F ASTILY (Fastily) · Wikimedia Commons · 4K 窗雨；裁剪、调色、静音循环及图像衍生作品保持 CC BY-SA 4.0",source:"https://commons.wikimedia.org/wiki/File:Raindrops_2_2016-05-17.webm",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"Erawan Waterfall by Don Ramey Logan.webm",author:"Don Ramey Logan · Wikimedia Commons · 4K 溪流瀑布；裁剪、调色、静音循环及图像衍生作品保持 CC BY-SA 4.0",source:"https://commons.wikimedia.org/wiki/File:Erawan_Waterfall_by_Don_Ramey_Logan.webm",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"Foggy forest trail.jpg",author:"Mar Mkrtchyan · Wikimedia Commons · 高清雾林摄影裁切与原创实时降雨",source:"https://commons.wikimedia.org/wiki/File:Foggy_forest_trail.jpg",license:"CC0 1.0",licenseURL:"https://creativecommons.org/publicdomain/zero/1.0/")
    ]
    var body: some View {
        List {
            Section("摄影背景") {
                Text("背景均取自真实摄影，进行裁切、色彩和光影调校。六种场景均为真实实拍视频，无音轨循环，也提供匹配的摄影帧与实时光影备用。高清窗雨与瀑布为原生 4K 实拍；高清雾林为 CC0 实拍摄影底图与原创实时雨雾，并不是录像。雨林无阳光直射，夜海使用真实月光和海浪。图片离线使用，原作者不代表认可静屿。")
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
