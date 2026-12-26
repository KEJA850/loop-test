import UIKit

// Attrappe, nur zum Uebersetzen am PC.

public struct PHPickerFilter: Sendable { public static let images = PHPickerFilter() }
public struct PHPickerConfiguration {
    public init() {}
    public var filter: PHPickerFilter?
    public var selectionLimit = 1
}
public struct PHPickerResult { public let itemProvider: NSItemProvider }
@MainActor @preconcurrency public protocol PHPickerViewControllerDelegate: AnyObject {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult])
}
@MainActor public class PHPickerViewController: UIViewController {
    public init(configuration: PHPickerConfiguration) { super.init(nibName: nil, bundle: nil) }
    public required init?(coder: NSCoder) { nil }
    public weak var delegate: (any PHPickerViewControllerDelegate)?
}
open class NSItemProvider: NSObject, @unchecked Sendable {
    @discardableResult open func loadDataRepresentation(
        forTypeIdentifier typeIdentifier: String, completionHandler: @escaping @Sendable (Data?, (any Error)?) -> Void
    ) -> Progress { Progress(totalUnitCount: 1) }
}
