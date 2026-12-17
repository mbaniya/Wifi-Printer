import SwiftUI
import VisionKit

struct DocumentScanner: UIViewControllerRepresentable {
    let finish: (Result<Data,Error>?) -> Void

    func makeCoordinator() -> Delegate { Delegate(finish) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    final class Delegate: NSObject, VNDocumentCameraViewControllerDelegate {
        let finish: (Result<Data,Error>?) -> Void
        init(_ finish: @escaping (Result<Data,Error>?) -> Void) { self.finish = finish }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            finish(nil)
        }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            finish(.failure(error))
        }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            guard (1...20).contains(scan.pageCount) else {
                finish(.failure(PrintError.message("Scan 1–20 pages at a time."))); return
            }
            let bounds = CGRect(x:0,y:0,width:595,height:842)
            let pdf = UIGraphicsPDFRenderer(bounds:bounds).pdfData { pdf in
                for i in 0..<scan.pageCount {
                    autoreleasepool {
                        let photo = scan.imageOfPage(at:i)
                        let factor = min(bounds.width/photo.size.width,bounds.height/photo.size.height)
                        let w = photo.size.width*factor, h = photo.size.height*factor
                        pdf.beginPage()
                        photo.draw(in:CGRect(x:(bounds.width-w)/2,y:(bounds.height-h)/2,width:w,height:h))
                    }
                }
            }
            finish(.success(pdf))
        }
    }
}
