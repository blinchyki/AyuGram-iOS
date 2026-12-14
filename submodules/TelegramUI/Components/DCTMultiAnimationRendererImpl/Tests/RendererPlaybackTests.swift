import Foundation
import XCTest
import SwiftSignalKit
import AnimationCache
import MultiAnimationRenderer
@testable import DCTMultiAnimationRendererImpl

final class RendererPlaybackTests: XCTestCase {
    private final class Cache: AnimationCache {
        func get(sourceId: String, size: CGSize, fetch: @escaping (AnimationCacheFetchOptions) -> Disposable) -> Signal<AnimationCacheItemResult, NoError> {
            let frame = AnimationCacheItemFrame(format: .rgba(data: Data(repeating: 0, count: 1024), width: 16, height: 16, bytesPerRow: 64), duration: 1.0 / 30.0)
            let item = AnimationCacheItem(numFrames: 2, advanceImpl: { _, _ in
                return AnimationCacheItem.AdvanceResult(frame: frame, didLoop: false)
            }, resetImpl: {})
            return .single(AnimationCacheItemResult(item: item, isFinal: true))
        }

        func getFirstFrameSynchronously(sourceId: String, size: CGSize) -> AnimationCacheItem? {
            return nil
        }

        func getFirstFrame(queue: Queue, sourceId: String, size: CGSize, fetch: ((AnimationCacheFetchOptions) -> Disposable)?, completion: @escaping (AnimationCacheItemResult) -> Void) -> Disposable {
            completion(AnimationCacheItemResult(item: nil, isFinal: true))
            return EmptyDisposable
        }
    }

    private final class Target: MultiAnimationRenderTarget {
        var onFirstFrame: (() -> Void)?

        override func transitionToContents(_ contents: AnyObject, didLoop: Bool) {
            let callback = self.onFirstFrame
            self.onFirstFrame = nil
            callback?()
        }
    }

    private func add(_ target: Target, to renderer: DCTMultiAnimationRendererImpl, id: String = "a") -> Disposable {
        return renderer.add(target: target, cache: Cache(), itemId: id, unique: false, size: CGSize(width: 16, height: 16), fetch: { _ in EmptyDisposable })
    }

    func testDisposingOnlyActiveSharedTargetStopsUntilAnotherResumes() {
        let renderer = DCTMultiAnimationRendererImpl()
        let first = Target()
        let second = Target()
        first.shouldBeAnimating = true
        let a = self.add(first, to: renderer)
        let b = self.add(second, to: renderer)
        XCTAssertTrue(renderer.isPlaying)
        a.dispose()
        XCTAssertFalse(renderer.isPlaying)
        second.shouldBeAnimating = true
        XCTAssertTrue(renderer.isPlaying)
        b.dispose()
        XCTAssertFalse(renderer.isPlaying)
    }

    func testDeinitStopsPlaybackAndLateDisposeDoesNotRemoveReplacement() {
        let renderer = DCTMultiAnimationRendererImpl()
        var old: Target? = Target()
        old?.shouldBeAnimating = true
        let a = self.add(old!, to: renderer)
        XCTAssertTrue(renderer.isPlaying)
        old = nil
        XCTAssertFalse(renderer.isPlaying)
        let replacement = Target()
        replacement.shouldBeAnimating = true
        let b = self.add(replacement, to: renderer)
        a.dispose()
        XCTAssertTrue(renderer.isPlaying)
        b.dispose()
        XCTAssertFalse(renderer.isPlaying)
    }

    func testOtherItemKeepsPlaying() {
        let renderer = DCTMultiAnimationRendererImpl()
        let first = Target()
        let second = Target()
        first.shouldBeAnimating = true
        second.shouldBeAnimating = true
        let a = self.add(first, to: renderer)
        let b = self.add(second, to: renderer, id: "b")
        a.dispose()
        XCTAssertTrue(renderer.isPlaying)
        b.dispose()
        XCTAssertFalse(renderer.isPlaying)
    }

    func testFramesArriveWithEitherOrBothWorkersActive() {
        for active in [[true, false], [false, true], [true, true]] {
            let renderer = DCTMultiAnimationRendererImpl()
            let targets = [Target(), Target()]
            let delivered = self.expectation(description: "first frame")
            delivered.expectedFulfillmentCount = active.filter { $0 }.count
            var subscriptions: [Disposable] = []
            for (index, target) in targets.enumerated() {
                target.shouldBeAnimating = active[index]
                target.onFirstFrame = {
                    XCTAssertTrue(Thread.isMainThread)
                    XCTAssertTrue(active[index])
                    delivered.fulfill()
                }
                subscriptions.append(self.add(target, to: renderer, id: String(index)))
            }
            withExtendedLifetime(targets) {
                self.wait(for: [delivered], timeout: 3.0)
                subscriptions.forEach { $0.dispose() }
                XCTAssertFalse(renderer.isPlaying)
            }
        }
    }
}
