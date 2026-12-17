import Testing
import UIKit
@testable import ContinueControl

@MainActor
struct ContinueControlTests {
    @Test
    func `Action can finish continuing synchronously`() {
        let control = ContinueControl()
        var didTrigger = false

        control.addAction(UIAction { [weak control] _ in
            didTrigger = true
            #expect(control?.isContinuing == true)
            control?.finishContinuing()
        }, for: .primaryActionTriggered)

        control.startContinuing()

        #expect(didTrigger)
        #expect(!control.isContinuing)
    }

    @Test
    func `Moving control preserves each scroll view's bottom inset`() {
        let first = UIScrollView()
        let second = UIScrollView()
        second.contentInset.bottom = 20
        let control = ContinueControl()

        first.continueControl = control
        #expect(first.contentInset.bottom == control.height)

        second.continueControl = control
        #expect(first.contentInset.bottom == 0)
        #expect(second.contentInset.bottom == 20 + control.height)

        second.continueControl = nil
        #expect(second.contentInset.bottom == 20)
    }

    @Test
    func `Scroll view deallocates cleanly with attached control`() {
        weak var weakScrollView: UIScrollView?
        weak var weakControl: ContinueControl?

        autoreleasepool {
            let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
            let control = ContinueControl()
            scrollView.continueControl = control
            scrollView.layoutIfNeeded()
            weakScrollView = scrollView
            weakControl = control
            #expect(weakScrollView != nil)
            #expect(weakControl != nil)
        }

        #expect(weakScrollView == nil)
        #expect(weakControl == nil)
    }

    @Test
    func `Re-adding control to same scroll view does not duplicate constraints or inset`() {
        let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let control = ContinueControl()

        scrollView.continueControl = control
        let initialConstraintCount = control.constraints.count
        #expect(scrollView.contentInset.bottom == control.height)

        scrollView.addSubview(control)
        #expect(scrollView.contentInset.bottom == control.height)
        #expect(control.constraints.count == initialConstraintCount)
    }

    @Test
    func `Scrolling near bottom triggers continuing`() {
        let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 400))
        scrollView.contentSize = CGSize(width: 320, height: 1000)
        let control = ContinueControl()
        var triggerCount = 0

        control.addAction(UIAction { _ in
            triggerCount += 1
        }, for: .primaryActionTriggered)

        scrollView.continueControl = control
        #expect(triggerCount == 0)

        scrollView.contentOffset = CGPoint(x: 0, y: 600)
        #expect(triggerCount == 1)
        #expect(control.isContinuing)
    }
}
