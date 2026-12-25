import SwiftUI
import MetalKit
import QuartzCore

/// GPU perspective projection of an actual HDR photograph prepared to a local
/// equirectangular texture. Only one texture sample per pixel; never web streaming.
/// An aspect-matched photo is already underneath if Metal cannot initialize.
struct RainPanoramaView: UIViewRepresentable {
    let playing: Bool
    let economy: Bool
    let light: PhotographicRainLight

    final class Coordinator: NSObject, MTKViewDelegate {
        var queue: MTLCommandQueue?
        var pipeline: MTLRenderPipelineState?
        var texture: MTLTexture?
        var playing = false
        var lighting=PhotographicRainLight.overcast.shader
        let start = CACurrentMediaTime()

        func configure(_ view: MTKView, device: MTLDevice) -> Bool {
            do {
                guard let url = Bundle.main.url(forResource:"photo-rain-pano",withExtension:"jpg"),
                      let queue=device.makeCommandQueue() else { return false }
                let texture=try MTKTextureLoader(device:device).newTexture(URL:url,options:[
                    .SRGB:true, .origin:MTKTextureLoader.Origin.topLeft.rawValue
                ])
                let library=try device.makeLibrary(source:Self.shader,options:nil)
                let descriptor=MTLRenderPipelineDescriptor()
                descriptor.vertexFunction=library.makeFunction(name:"screenVertex")
                descriptor.fragmentFunction=library.makeFunction(name:"panoramaFragment")
                descriptor.colorAttachments[0].pixelFormat=view.colorPixelFormat
                let pipeline=try device.makeRenderPipelineState(descriptor:descriptor)
                self.queue=queue; self.texture=texture; self.pipeline=pipeline
                return true
            } catch {
                return false
            }
        }

        func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
        func draw(in view:MTKView) {
            guard view.drawableSize.width>0, view.drawableSize.height>0,
                  let queue, let pipeline, let texture,
                  let drawable=view.currentDrawable, let pass=view.currentRenderPassDescriptor,
                  let command=queue.makeCommandBuffer(),
                  let encoder=command.makeRenderCommandEncoder(descriptor:pass) else { return }
            let t=playing ? CACurrentMediaTime()-start:0
            let aspect=Float(view.drawableSize.width/view.drawableSize.height)
            let yaw=Float((-110.0 + sin(t*0.036)*1.45)*Double.pi/180)
            let pitch=Float((-6.0 + sin(t*0.031)*0.60)*Double.pi/180)
            let fov:Double=aspect<1 ? 76:58
            var camera=SIMD4<Float>(yaw,pitch,Float(tan(fov*Double.pi/360)),aspect)
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentTexture(texture,index:0)
            encoder.setFragmentBytes(&camera,length:MemoryLayout<SIMD4<Float>>.stride,index:0)
            var lightingUniform=lighting
            encoder.setFragmentBytes(&lightingUniform,length:MemoryLayout<SIMD4<Float>>.stride,index:1)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.endEncoding()
            command.present(drawable)
            command.commit()
        }

        private static let shader = """
        #include <metal_stdlib>
        using namespace metal;
        struct ScreenOut {
            float4 position [[position]];
            float2 uv;
        };
        vertex ScreenOut screenVertex(uint index [[vertex_id]]) {
            const float2 positions[3] = {float2(-1,-1),float2(3,-1),float2(-1,3)};
            ScreenOut out;
            float2 p=positions[index];
            out.position=float4(p,0,1);
            out.uv=float2(p.x*0.5+0.5,0.5-p.y*0.5);
            return out;
        }
        fragment float4 panoramaFragment(ScreenOut in [[stage_in]],
                                         texture2d<float> panorama [[texture(0)]],
                                         constant float4& cam [[buffer(0)]],
                                         constant float4& light [[buffer(1)]]) {
            constexpr sampler s(coord::normalized,address::repeat,filter::linear);
            float q=(in.uv.x-0.5)*2.0*cam.z*cam.w;
            float r=(0.5-in.uv.y)*2.0*cam.z;
            float dy=r*cos(cam.y)+sin(cam.y);
            float dz=cos(cam.y)-r*sin(cam.y);
            float dx=q*cos(cam.x)+dz*sin(cam.x);
            float dz2=dz*cos(cam.x)-q*sin(cam.x);
            float3 ray=normalize(float3(dx,dy,dz2));
            const float pi=3.14159265359;
            float u=fract(atan2(ray.x,ray.z)/(2.0*pi)+0.5);
            float v=clamp(0.5-asin(clamp(ray.y,-1.0,1.0))/pi,0.0001,0.9999);
            float3 rgb=panorama.sample(s,float2(u,v)).rgb;
            const float lum=dot(rgb,float3(0.2126,0.7152,0.0722));
            rgb=mix(float3(lum),rgb,light.y)*light.x;
            rgb*=float3(1.0-light.z*0.30,1.0+light.z*0.05,1.0+light.z*0.14);
            rgb/=1.0+lum*light.w;
            return float4(rgb,1.0);
        }
        """
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context:Context)->UIView {
        guard let device=MTLCreateSystemDefaultDevice() else { return UIView() }
        let view=MTKView(frame:.zero,device:device)
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.framebufferOnly=true
        view.isUserInteractionEnabled=false
        view.isOpaque=false
        view.clearColor=MTLClearColorMake(0,0,0,0)
        guard context.coordinator.configure(view,device:device) else { return UIView() }
        view.delegate=context.coordinator
        view.preferredFramesPerSecond=economy ? 15:30
        context.coordinator.playing=playing
        context.coordinator.lighting=light.shader
        view.enableSetNeedsDisplay = !playing
        view.isPaused = !playing
        if !playing { view.setNeedsDisplay() }
        return view
    }
    func updateUIView(_ view:UIView,context:Context) {
        guard let view=view as? MTKView else { return }
        let changed=context.coordinator.playing != playing || context.coordinator.lighting != light.shader
        context.coordinator.playing=playing
        context.coordinator.lighting=light.shader
        view.preferredFramesPerSecond=economy ? 15:30
        view.enableSetNeedsDisplay = !playing
        view.isPaused = !playing
        if !playing && changed { view.setNeedsDisplay() }
    }
    static func dismantleUIView(_ uiView:UIView,coordinator:Coordinator) {
        if let view=uiView as? MTKView { view.isPaused=true;view.delegate=nil }
        coordinator.pipeline=nil;coordinator.texture=nil;coordinator.queue=nil
    }
}
