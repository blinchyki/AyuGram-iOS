import Foundation
import CoreGraphics
import TelegramCore

// A message row the chat history has on screen: its frame in the list's coordinates and the messages it shows (an
// album shows several).
public struct ChatHistoryVisibleReadRow {
    public var frame: CGRect
    public var messages: [EngineMessage.Index]

    public init(frame: CGRect, messages: [EngineMessage.Index]) {
        self.frame = frame
        self.messages = messages
    }
}

// The newest message the chat reads from the rows on screen, or nil when no row counts. Frames and `topInset` are in list
// space: in the rotated chat history the list's top inset is the input panel at the bottom of the screen. A row hidden
// under the top inset does not count; one that starts up to 100 points above it does, as does a taller one holding
// `lastMessageId`, the newest message of a history that is loaded to its end. In a thread (`isThread`: a forum topic, a
// reply thread, a monoforum thread) the read goes up to a cloud message id, so a row holding a message of another
// namespace is left out.
public func chatHistoryMaxVisibleReadIndex(rows: [ChatHistoryVisibleReadRow], topInset: CGFloat, lastMessageId: EngineMessage.Id?, isThread: Bool) -> EngineMessage.Index? {
    var accumulator = ChatHistoryVisibleReadIndexAccumulator(topInset: topInset, lastMessageId: lastMessageId, isThread: isThread)
    for row in rows {
        accumulator.add(frame: row.frame, messages: row.messages)
    }
    return accumulator.maxMessage
}

public struct ChatHistoryVisibleReadIndexAccumulator {
    private let topInset: CGFloat
    private let lastMessageId: EngineMessage.Id?
    private let isThread: Bool
    public private(set) var maxMessage: EngineMessage.Index?

    public init(topInset: CGFloat, lastMessageId: EngineMessage.Id?, isThread: Bool) {
        self.topInset = topInset
        self.lastMessageId = lastMessageId
        self.isThread = isThread
    }

    public mutating func add(frame: CGRect, message: EngineMessage.Index) {
        self.add(frame: frame, messages: CollectionOfOne(message))
    }

    public mutating func add<S: Sequence>(frame: CGRect, messages: S) where S.Element == EngineMessage.Index {
        if frame.maxY < self.topInset {
            return
        }
        var matches = frame.minY >= self.topInset - 100.0
        if !matches && self.lastMessageId == nil {
            return
        }
        var candidate = self.maxMessage
        for message in messages {
            if self.isThread && message.id.namespace != Namespaces.Message.Cloud {
                return
            }
            if !matches && message.id == self.lastMessageId {
                matches = true
            }
            if let current = candidate, current >= message {
                continue
            }
            candidate = message
        }
        if matches {
            self.maxMessage = candidate
        }
    }
}
