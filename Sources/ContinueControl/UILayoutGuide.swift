import UIKit

@MainActor
final class ScrollContentLayoutGuide: UILayoutGuide {
    override var owningView: UIView? {
        didSet { didSetOwningView(owningView) }
    }
    
    private var observations: [NSKeyValueObservation] = []
    private var constraints: [NSLayoutConstraint] = []
    private var topConstraint: NSLayoutConstraint? = nil
    private var heightConstraint: NSLayoutConstraint? = nil
    
    func detach() {
        observations.forEach { $0.invalidate() }
        observations.removeAll()
        NSLayoutConstraint.deactivate(constraints)
        constraints.removeAll()
        topConstraint = nil
        heightConstraint = nil
    }
    
    func didSetOwningView(_ owningView: UIView?) {
        detach()
        guard let scrollView = owningView as? UIScrollView else {
            return
        }
        
        let topConstraint = topAnchor.constraint(
            equalTo: scrollView.topAnchor,
            constant: -scrollView.contentOffset.y
        )
        let heightConstraint = heightAnchor.constraint(
            equalToConstant: scrollView.contentSize.height
        )
        let leadingConstraint = leadingAnchor.constraint(
            equalTo: scrollView.frameLayoutGuide.leadingAnchor
        )
        let trailingConstraint = trailingAnchor.constraint(
            equalTo: scrollView.frameLayoutGuide.trailingAnchor
        )
        self.topConstraint = topConstraint
        self.heightConstraint = heightConstraint
        self.constraints = [
            topConstraint,
            heightConstraint,
            leadingConstraint,
            trailingConstraint,
        ]
        NSLayoutConstraint.activate(constraints)
        
        observations = [
            scrollView.observe(\.contentSize, options: [.new]) { [weak self] scrollView, _ in
                guard Thread.isMainThread else { return }
                MainActor.assumeIsolated {
                    self?.heightConstraint?.constant = scrollView.contentSize.height
                }
            },
            scrollView.observe(\.contentOffset, options: [.new]) { [weak self] scrollView, _ in
                guard Thread.isMainThread else { return }
                MainActor.assumeIsolated {
                    self?.topConstraint?.constant = -scrollView.contentOffset.y
                }
            },
        ]
    }
}
