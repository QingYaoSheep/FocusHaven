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
        Credit(title:"Tropical rainforest in Sangha Trinational.jpg",author:"JosepMGracia · 独立横构图雨林摄影与原创动态雨雾；裁切、调色、动画与静帧",source:"https://commons.wikimedia.org/wiki/File:Tropical_rainforest_in_Sangha_Trinational.jpg",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"Rainforest vertical.jpg",author:"T. R. Shankar Raman · 独立纵构图雨林摄影、裁切与原创实时天气；裁切、调色、动画与静帧",source:"https://commons.wikimedia.org/wiki/File:Rainforest_vertical.jpg",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"Snowy forest in Vuosaari.jpg",author:"JIP · 冬夜摄影与原创飘雪动画；裁切、调色、动画与静帧",source:"https://commons.wikimedia.org/wiki/File:Snowy_forest_in_Vuosaari.jpg",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"Andaman Sea at night, Moonset, Moonlight.jpg",author:"© Vyacheslav Argenberg · 月夜海面摄影与原创水波动画；裁切、调色、动画与静帧",source:"https://commons.wikimedia.org/wiki/File:Andaman_Sea_at_night,_Moonset,_Moonlight.jpg",license:"CC BY 4.0",licenseURL:"https://creativecommons.org/licenses/by/4.0/"),
        Credit(title:"Split Rock Falls: Details",author:"NPS Video/M. Quinn · Grand Canyon National Park · 石间水纹实拍；截段、调色、静音循环、降噪、重编码及静帧",source:"https://www.nps.gov/media/video/view.htm?id=B47294E5-155D-451F-67A75D76D561669B",license:"Public domain · NPS 影像许可",licenseURL:"https://home.nps.gov/grca/learn/photosmultimedia/b-roll_hd25.htm"),
        Credit(title:"Fireplace 1 2021-02-14.webm",author:"F ASTILY (Fastily) · Wikimedia Commons · 壁炉实拍；裁切、调色、降采样、静音循环、降噪、重编码与图像衍生作品，均保留 CC BY-SA 4.0",source:"https://commons.wikimedia.org/wiki/File:Fireplace_1_2021-02-14.webm",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"Raindrops 2 2016-05-17.webm",author:"F ASTILY (Fastily) · Wikimedia Commons · 4K／1080p 窗雨；裁切、调色、降采样、重编码、静音循环、静帧及缩略图；均为 CC BY-SA 4.0 改编作品",source:"https://commons.wikimedia.org/wiki/File:Raindrops_2_2016-05-17.webm",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
        Credit(title:"Erawan Waterfall by Don Ramey Logan.webm",author:"Don Ramey Logan · Wikimedia Commons · 4K 溪流瀑布；裁剪、调色、静音循环及图像衍生作品保持 CC BY-SA 4.0",source:"https://commons.wikimedia.org/wiki/File:Erawan_Waterfall_by_Don_Ramey_Logan.webm",license:"CC BY-SA 4.0",licenseURL:"https://creativecommons.org/licenses/by-sa/4.0/"),
    ]
    var body: some View {
        List {
            Section("摄影背景") {
                Text("窗雨、溪流与壁炉使用静音实拍循环；雨林、雪夜与夜海用真实摄影与原创动态效果，并非拍摄到的降雨、降雪或海浪录像。雨林横竖构图分别来自真实热带雨林，窗雨与瀑布另有原生 4K 实拍。所有场景离线使用，原作者不代表认可静屿。")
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
                Text("标准窗雨、高清窗雨、高清瀑布及壁炉的适用许可允许依 CC BY-SA 4.0 条款复制、改编和再分发；标准石间水纹素材依据 NPS 公有领域影像集合声明使用，不代表 NPS 背书。其余素材遵循各自的许可。原作者不代表认可静屿。")
            }
        }.navigationTitle("摄影背景来源").navigationBarTitleDisplayMode(.inline)
    }
}
