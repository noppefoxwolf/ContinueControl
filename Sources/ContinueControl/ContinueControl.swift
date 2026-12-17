import Accelerate
import UIKit
import os

fileprivate let logger = Logger(
    subsystem: (Bundle.main.bundleIdentifier ?? "ContinueControl") + ".logger",
    category: #file
)

@MainActor
open class ContinueControl: UIControl {
    #if os(iOS)
    let feedbackGenerator = UIImpactFeedbackGenerator(style: .soft)
    #endif
    let indicatorView = UIActivityIndicatorView(style: .medium)
    let height: CGFloat = 60
    let layoutGuide = ScrollContentLayoutGuide()
    private var visibilityObservations: [NSKeyValueObservation] = []
    private var layoutConstraints: [NSLayoutConstraint] = []
    private weak var attachedScrollView: UIScrollView?
    private var addedBottomInset: CGFloat = 0
    private var lastIsVisible: Bool?
    var scrollView: UIScrollView? { superview as? UIScrollView }
    open private(set) var isContinuing: Bool = false

    public init() {
        super.init(frame: .null)
        backgroundColor = .clear
        translatesAutoresizingMaskIntoConstraints = false
        addSubview(indicatorView)
        indicatorView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            indicatorView.centerXAnchor.constraint(equalTo: centerXAnchor),
            centerYAnchor.constraint(equalTo: indicatorView.centerYAnchor),
        ])
    }

    required public init?(coder: NSCoder) {
        fatalError()
    }
    
    private func detachObservations() {
        visibilityObservations.forEach { $0.invalidate() }
        visibilityObservations.removeAll()
        lastIsVisible = nil
        layoutGuide.detach()
    }
    
    private func deactivateLayoutConstraints() {
        NSLayoutConstraint.deactivate(layoutConstraints)
        layoutConstraints.removeAll()
    }
    
    open override func willMove(toSuperview newSuperview: UIView?) {
        super.willMove(toSuperview: newSuperview)
        detachObservations()
        deactivateLayoutConstraints()
        
        if let oldScrollView = attachedScrollView {
            if layoutGuide.owningView === oldScrollView {
                oldScrollView.removeLayoutGuide(layoutGuide)
            }
            if addedBottomInset != 0 {
                oldScrollView.contentInset.bottom -= addedBottomInset
            }
        }
        addedBottomInset = 0
        attachedScrollView = nil
        
        if let newScrollView = newSuperview as? UIScrollView {
            attachedScrollView = newScrollView
            newScrollView.addLayoutGuide(layoutGuide)
            
            if newScrollView.contentInset.bottom.isFinite {
                addedBottomInset = height
                newScrollView.contentInset.bottom += height
            }
        }
    }
    
    open override func didMoveToSuperview() {
        super.didMoveToSuperview()
        detachObservations()
        deactivateLayoutConstraints()
        
        if let scrollView {
            if layoutGuide.owningView !== scrollView {
                scrollView.addLayoutGuide(layoutGuide)
            } else {
                layoutGuide.didSetOwningView(scrollView)
            }
            
            let height = self.height
            let constraints = [
                topAnchor.constraint(
                    equalTo: layoutGuide.bottomAnchor
                ),
                leadingAnchor.constraint(
                    equalTo: layoutGuide.leadingAnchor
                ),
                trailingAnchor.constraint(
                    equalTo: layoutGuide.trailingAnchor
                ),
                heightAnchor.constraint(
                    equalToConstant: height
                ),
            ]
            layoutConstraints = constraints
            NSLayoutConstraint.activate(constraints)
            
            let onChange: @Sendable (UIScrollView, Any) -> Void = { [weak self] scrollView, _ in
                guard Thread.isMainThread else { return }
                MainActor.assumeIsolated {
                    self?.evaluateContinuingVisibility(for: scrollView)
                }
            }
            visibilityObservations = [
                scrollView.observe(\.contentSize, options: [.new], changeHandler: onChange),
                scrollView.observe(\.contentOffset, options: [.new], changeHandler: onChange),
                scrollView.observe(\.contentInset, options: [.new], changeHandler: onChange),
                scrollView.observe(\.safeAreaInsets, options: [.new], changeHandler: onChange),
                scrollView.observe(\.bounds, options: [.new], changeHandler: onChange),
            ]
            evaluateContinuingVisibility(for: scrollView)
        }
    }
    
    private func evaluateContinuingVisibility(for scrollView: UIScrollView) {
        let isVisible = scrollView.needsScrollContentSize
            && scrollView.inversedContentOffset.y >= -height
        guard isVisible != lastIsVisible else { return }
        lastIsVisible = isVisible
        if isVisible {
            startContinuing()
        }
    }
    
    /// beginContinuing when not isContinuing and trigger action.
    public func startContinuing() {
        guard !isContinuing else { return }
        beginContinuing()
        triggerPrimaryAction()
    }
    
    func triggerPrimaryAction() {
#if os(iOS)
        feedbackGenerator.impactOccurred()
        #endif
        sendActions(for: .primaryActionTriggered)
    }
    
    open func beginContinuing() {
        isContinuing = true
        indicatorView.startAnimating()
    }
    
    open func endContinuing() {
        isContinuing = false
        indicatorView.stopAnimating()
    }
    
    /// endContinuing when isContinuing
    public func finishContinuing() {
        guard isContinuing else { return }
        endContinuing()
    }
}

extension UIScrollView {
    /// contentOffset from bottom
    var inversedContentOffset: CGPoint {
        var point: CGPoint = .zero
        point.y += contentOffset.y.rounded()
        point.y -= contentSize.height.rounded()
        point.y += bounds.height.rounded()
        point.y -= safeAreaInsets.bottom.rounded()
        point.y -= contentInset.bottom.rounded()
        return point
    }
    
    /// contentSize bigger than visible contentSize
    var needsScrollContentSize: Bool {
        var visibleContentSize: CGSize = .zero
        visibleContentSize.height = bounds.height.rounded()
        guard visibleContentSize.height > 0 else { return false }
        visibleContentSize.height -= safeAreaInsets.top.rounded()
        visibleContentSize.height -= safeAreaInsets.bottom.rounded()
        return contentSize.height.rounded() > visibleContentSize.height.rounded()
    }
}
