import Foundation
import Testing
@testable import muninn_menubar

@Suite("Panel placement")
struct PanelPlacementTests {
    let panel = CGSize(width: 380, height: 420)
    let main = CGRect(x: 0, y: 0, width: 1440, height: 875)

    @Test func centredUnderTheIcon() {
        let origin = PanelPlacement.origin(panel: panel, icon: CGRect(x: 1000, y: 875, width: 24, height: 25), visible: main)
        #expect(origin == CGPoint(x: 822, y: 455))
    }

    @Test func keptInsideTheRightEdge() {
        let origin = PanelPlacement.origin(panel: panel, icon: CGRect(x: 1410, y: 875, width: 24, height: 25), visible: main)
        #expect(origin.x == 1060)
    }

    @Test func staysOnASecondDisplayWithItsIcon() {
        let second = CGRect(x: 1440, y: 200, width: 1920, height: 1055)
        let origin = PanelPlacement.origin(panel: panel, icon: CGRect(x: 3000, y: 1255, width: 24, height: 25), visible: second)
        #expect(origin == CGPoint(x: 2822, y: 835))
    }

    @Test func anIconHiddenAboveTheDisplayDoesNotPullThePanelOffIt() {
        let origin = PanelPlacement.origin(panel: panel, icon: CGRect(x: 700, y: 930, width: 24, height: 25), visible: main)
        #expect(origin.y == 455)
    }
}
