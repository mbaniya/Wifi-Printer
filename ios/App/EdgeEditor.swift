#if !PRINT_SHARE
import SwiftUI
import CoreImage
import ImageIO
import PhotosUI

struct ScanSource: Identifiable {
    let id=UUID()
    let image: UIImage
    static func decode(_ bytes:Data) throws -> ScanSource {
        guard bytes.count <= 32*1024*1024,
              let source=CGImageSourceCreateWithData(bytes as CFData,nil),
              let thumb=CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceThumbnailMaxPixelSize:2500
              ] as CFDictionary) else { throw PrintError.message("Choose a photo under 32 MB.") }
        return ScanSource(image:UIImage(cgImage:thumb))
    }
    #if targetEnvironment(simulator)
    static func sample() -> ScanSource {
        let image=UIGraphicsImageRenderer(size:CGSize(width:340,height:440)).image { ctx in
            UIColor.brown.setFill();ctx.fill(CGRect(x:0,y:0,width:340,height:440))
            UIColor.white.setFill();ctx.fill(CGRect(x:34,y:44,width:272,height:352))
            ("INVOICE" as NSString).draw(at:CGPoint(x:62,y:78),withAttributes:[.foregroundColor:UIColor.black,.font:UIFont.boldSystemFont(ofSize:21)])
            for i in 0..<8 {
                UIColor.lightGray.setFill();ctx.fill(CGRect(x:62,y:CGFloat(140+i*24),width:210,height:5))
            }
        }
        return ScanSource(image:image)
    }
    #endif
}

struct EdgeEditor: View {
    let source: ScanSource
    let complete:(Data)->Void
    @Environment(\.dismiss) private var close
    private static let initial=[CGPoint(x:0.1,y:0.1),CGPoint(x:0.9,y:0.1),CGPoint(x:0.9,y:0.9),CGPoint(x:0.1,y:0.9)]
    @State private var points=EdgeEditor.initial
    @State private var moving:Int?
    @State private var rotation=0
    @State private var warning=""
    @State private var processing=false
    private func editor(_ size:CGSize) -> some View {
        let zoom=min(size.width/source.image.size.width,size.height/source.image.size.height)
        let w=source.image.size.width*zoom,h=source.image.size.height*zoom
        let positions=points.map{CGPoint(x:$0.x*w,y:$0.y*h)}
        return ZStack(alignment:.topLeading) {
            Image(uiImage:source.image).resizable().frame(width:w,height:h)
            Path { line in line.addLines(positions);line.closeSubpath() }.stroke(Color.cyan,lineWidth:2)
            ForEach(0..<4,id:\.self) { i in
                Circle().fill(.white).overlay(Circle().stroke(.cyan,lineWidth:3))
                    .frame(width:18,height:18).frame(width:46,height:46).contentShape(Rectangle())
                    .position(positions[i]).accessibilityLabel("Corner \(i+1)")
                    .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("paper")).onChanged { value in
                        moving=i
                        points[i]=CGPoint(x:min(1,max(0,value.location.x/w)),y:min(1,max(0,value.location.y/h)))
                    }.onEnded { _ in moving=nil })
            }
            if let moving {
                let pos=positions[moving]
                Image(uiImage:source.image).resizable().frame(width:w*2.6,height:h*2.6)
                    .offset(x:(w/2-pos.x)*2.6,y:(h/2-pos.y)*2.6)
                    .frame(width:100,height:100).background(.black).clipShape(Circle())
                    .overlay(Circle().stroke(.white,lineWidth:3)).overlay(Image(systemName:"plus").foregroundStyle(.cyan))
                    .position(x:pos.x<w/2 ? w-55:55,y:55).allowsHitTesting(false)
            }
        }.frame(width:w,height:h).coordinateSpace(name:"paper")
            .frame(width:size.width,height:size.height)
    }
    var body:some View {
        NavigationStack {
            VStack(spacing:16) {
                GeometryReader { geo in editor(geo.size) }.padding(16)
                Text(warning.isEmpty ? "Drag the corners to fit the page" : warning)
                HStack {
                    Button("Cancel") { close() }.buttonStyle(.bordered)
                    Spacer()
                    Button { rotation=(rotation+1)%4 } label: { Label(rotation==0 ? "Rotate" : "\(rotation*90)°",systemImage:"rotate.right") }
                        .buttonStyle(.bordered)
                    Spacer()
                    Button("Done") { apply() }.buttonStyle(.borderedProminent)
                }.padding().background(.thinMaterial)
            }.navigationTitle("Adjust edges").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Reset") { points=Self.initial;rotation=0 } }
                .disabled(processing)
        }.preferredColorScheme(.dark).interactiveDismissDisabled(processing)
    }
    private func apply(){
        guard let bitmap=source.image.cgImage else {return}
        let corners=points, turns=rotation
        for i in 0..<4 {
            let a=corners[i],b=corners[(i+1)%4],c=corners[(i+2)%4]
            guard (b.x-a.x)*(c.y-b.y)-(b.y-a.y)*(c.x-b.x)>0.004 else {
                warning="Keep the corners in order and apart.";return
            }
        }
        processing=true
        Task {
            let result=await Task.detached(priority:.userInitiated) { () -> Data? in
                let original=CIImage(cgImage:bitmap)
                var params=[String:Any]()
                for (index,key) in ["inputTopLeft","inputTopRight","inputBottomRight","inputBottomLeft"].enumerated() {
                    let p=corners[index]
                    params[key]=CIVector(x:p.x*original.extent.width,y:(1-p.y)*original.extent.height)
                }
                let fixed=original.applyingFilter("CIPerspectiveCorrection",parameters:params)
                    .oriented([CGImagePropertyOrientation.up,.right,.down,.left][turns])
                guard fixed.extent.width>1,fixed.extent.height>1,max(fixed.extent.width,fixed.extent.height)<=4000,
                      let cg=CIContext().createCGImage(fixed,from:fixed.extent) else { return nil }
                let rect=CGRect(origin:.zero,size:CGSize(width:CGFloat(cg.width),height:CGFloat(cg.height)))
                return UIGraphicsPDFRenderer(bounds:rect).pdfData { ctx in
                    ctx.beginPage();UIImage(cgImage:cg).draw(in:rect)
                }
            }.value
            processing=false
            if let result { complete(result);close() } else { warning="Try a wider crop." }
        }
    }
}
#endif
