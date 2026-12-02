import SwiftUI
import VisionKit
import Vision

struct NetworkingCardScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    let onError: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }
    func makeUIViewController(
        context: Context
    ) -> DataScannerViewController {

        let controller = DataScannerViewController(
            recognizedDataTypes: [
                .barcode(symbologies: [VNBarcodeSymbology.qr])
            ],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighlightingEnabled: true
        )

        controller.delegate = context.coordinator

        Task { @MainActor [weak controller] in
            do {
                try controller?.startScanning()
            } catch {
                onError(error.localizedDescription)
            }
        }

        return controller
    }
    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}
    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) { controller.stopScanning(); controller.delegate = nil }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let parent: NetworkingCardScanner
        private var finished = false
        init(parent: NetworkingCardScanner) { self.parent = parent }
        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !finished else { return }
            for item in addedItems {
                if case .barcode(let barcode) = item, let value = barcode.payloadStringValue {
                    finished = true
                    dataScanner.stopScanning()
                    parent.onCode(value)
                    return
                }
            }
        }
        func dataScanner(_ dataScanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            guard !finished else { return }
            finished = true
            parent.onError(error.localizedDescription)
        }
    }
}
