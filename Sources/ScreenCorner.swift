import Foundation

enum ScreenCorner: String, CaseIterable {
    case topLeft = "左上角"
    case topRight = "右上角"
    case bottomLeft = "左下角"
    case bottomRight = "右下角"

    func origin(for size: NSSize, in visibleFrame: NSRect) -> NSPoint {
        let horizontalRoom = max(0, visibleFrame.width - size.width)
        let verticalRoom = max(0, visibleFrame.height - size.height)
        let horizontalInset = min(16, horizontalRoom / 2)
        let verticalInset = min(16, verticalRoom / 2)
        let isRight = self == .topRight || self == .bottomRight
        let isTop = self == .topLeft || self == .topRight
        return NSPoint(x: visibleFrame.minX + (isRight ? horizontalRoom - horizontalInset : horizontalInset),
                       y: visibleFrame.minY + (isTop ? verticalRoom - verticalInset : verticalInset))
    }
}
