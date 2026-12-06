import OpenMacPhotoPicker

public struct PHPickerFilter {
    private let mediaType: UInt8
    public static var images: PHPickerFilter { PHPickerFilter(mediaType: 1) }
}

public struct PHPickerConfiguration {
    public var selectionLimit: Int = 1
    public var filter: PHPickerFilter? = nil
    public init() {}
}

public struct PHPickerResult {
    public let itemProvider: NSItemProvider
}

public protocol PHPickerViewControllerDelegate: AnyObject {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult])
}

private final class PickerState: NSObject {
    weak var delegate: (any PHPickerViewControllerDelegate)?
}

extension PHPickerViewController {
    public convenience init(configuration: PHPickerConfiguration) {
        self.init(openMacPicker: 1)
        openMacState = PickerState()
        openMacCancel = { [weak self] in
            guard let self else { return }
            if let delegate = self.delegate {
                delegate.picker(self, didFinishPicking: [])
            } else {
                self.dismiss(self)
            }
        }
    }

    public var delegate: (any PHPickerViewControllerDelegate)? {
        get { (openMacState as? PickerState)?.delegate }
        set { (openMacState as? PickerState)?.delegate = newValue }
    }
}
