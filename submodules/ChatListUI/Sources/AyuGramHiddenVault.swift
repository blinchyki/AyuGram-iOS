import Foundation
import UIKit
import LocalAuthentication
import SwiftSignalKit
import Display
import TelegramCore
import AccountContext
import TelegramPresentationData
import PresentationDataUtils
import ItemListUI
import SGSimpleSettings
import SGStrings

public enum AyuGramVaultAuthResult {
    case success
    case failed
    case unavailable
}

public func ayuGramVaultBiometryName(locale: String) -> String {
    let context = LAContext()
    if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) {
        switch context.biometryType {
        case .faceID:
            return "Face ID"
        case .touchID:
            return "Touch ID"
        default:
            break
        }
    }
    return i18n("Ayu.Vault.Passcode", locale)
}

public func ayuGramAuthenticateVault(locale: String, completion: @escaping (AyuGramVaultAuthResult) -> Void) {
    let context = LAContext()
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
        completion(.unavailable)
        return
    }
    context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: i18n("Ayu.Vault.Reason", locale), reply: { success, _ in
        DispatchQueue.main.async {
            completion(success ? .success : .failed)
        }
    })
}

public func ayuGramOpenHiddenVault(context: AccountContext, push: @escaping (ViewController) -> Void, present: @escaping (ViewController) -> Void) {
    let locale = context.sharedContext.currentPresentationData.with { $0 }.strings.baseLanguageCode
    ayuGramAuthenticateVault(locale: locale, completion: { result in
        switch result {
        case .success:
            push(ayuGramHiddenVaultController(context: context))
        case .unavailable:
            ayuHiddenToast(context: context, text: i18n("Ayu.Vault.Unavailable", locale), undoText: nil, present: present)
        case .failed:
            break
        }
    })
}

func ayuGramHideChatInVault(context: AccountContext, peerId: EnginePeer.Id, wasMuted: Bool, present: @escaping (ViewController) -> Void) {
    let locale = context.sharedContext.currentPresentationData.with { $0 }.strings.baseLanguageCode
    guard AyuGramHiddenChats.shared.addToVault(peerId: peerId.toInt64(), wasMuted: wasMuted) else {
        return
    }
    if !wasMuted {
        let _ = context.engine.peers.updatePeerMuteSetting(peerId: peerId, threadId: nil, muteInterval: Int32.max).startStandalone()
    }
    ayuHiddenToast(context: context, text: i18n("Ayu.Vault.Done", locale, ayuGramVaultBiometryName(locale: locale)), undoText: nil, present: present)
}

private final class AyuVaultArguments {
    let context: AccountContext
    let add: () -> Void
    let select: (EnginePeer) -> Void

    init(context: AccountContext, add: @escaping () -> Void, select: @escaping (EnginePeer) -> Void) {
        self.context = context
        self.add = add
        self.select = select
    }
}

private enum AyuVaultSection: Int32 {
    case chats
}

private enum AyuVaultEntry: ItemListNodeEntry {
    case add(String)
    case chat(Int, EnginePeer, String, Bool)
    case info(String)

    var section: ItemListSectionId {
        return AyuVaultSection.chats.rawValue
    }

    var stableId: Int {
        switch self {
        case .add:
            return 0
        case let .chat(index, _, _, _):
            return 10 + index
        case .info:
            return Int.max
        }
    }

    static func < (lhs: AyuVaultEntry, rhs: AyuVaultEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    static func == (lhs: AyuVaultEntry, rhs: AyuVaultEntry) -> Bool {
        switch lhs {
        case let .add(text):
            if case let .add(otherText) = rhs {
                return text == otherText
            }
            return false
        case let .chat(index, peer, label, editing):
            if case let .chat(otherIndex, otherPeer, otherLabel, otherEditing) = rhs {
                return index == otherIndex && peer == otherPeer && label == otherLabel && editing == otherEditing
            }
            return false
        case let .info(text):
            if case let .info(otherText) = rhs {
                return text == otherText
            }
            return false
        }
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! AyuVaultArguments
        switch self {
        case let .add(text):
            return ItemListActionItem(presentationData: presentationData, title: text, kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.add()
            })
        case let .chat(_, peer, label, editing):
            return ItemListDisclosureItem(presentationData: presentationData, context: arguments.context, iconPeer: peer, title: peer.debugDisplayTitle, label: label, sectionId: self.section, style: .blocks, disclosureStyle: editing ? .none : .arrow, action: {
                arguments.select(peer)
            })
        case let .info(text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        }
    }
}

private func ayuVaultPeerIdsSignal() -> Signal<[Int64], NoError> {
    return Signal { subscriber in
        subscriber.putNext(AyuGramHiddenChats.shared.vaultPeerIds)
        let observer = NotificationCenter.default.addObserver(forName: AyuGramHiddenChats.didChangeNotification, object: nil, queue: nil, using: { _ in
            subscriber.putNext(AyuGramHiddenChats.shared.vaultPeerIds)
        })
        return ActionDisposable {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    |> distinctUntilChanged
}

private func ayuGramHiddenVaultController(context: AccountContext) -> ViewController {
    var addImpl: (() -> Void)?
    var selectImpl: ((EnginePeer) -> Void)?
    var closeImpl: (() -> Void)?

    let arguments = AyuVaultArguments(context: context, add: {
        addImpl?()
    }, select: { peer in
        selectImpl?(peer)
    })

    let editingValue = Atomic<Bool>(value: false)
    let editingPromise = ValuePromise<Bool>(false, ignoreRepeated: true)
    let setEditing: (Bool) -> Void = { value in
        let _ = editingValue.swap(value)
        editingPromise.set(value)
    }

    let dataSignal: Signal<([EnginePeer], [EnginePeer.Id: Int]), NoError> = ayuVaultPeerIdsSignal()
    |> mapToSignal { ids -> Signal<([EnginePeer], [EnginePeer.Id: Int]), NoError> in
        let peerIds = ids.map { EnginePeer.Id($0) }
        return context.engine.data.subscribe(
            EngineDataMap(peerIds.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))),
            EngineDataMap(peerIds.map { TelegramEngine.EngineData.Item.Messages.PeerUnreadCount(id: $0) })
        )
        |> map { peers, unread -> ([EnginePeer], [EnginePeer.Id: Int]) in
            var result: [EnginePeer] = []
            for id in peerIds {
                if let peer = peers[id] ?? nil {
                    result.append(peer)
                }
            }
            return (result, unread)
        }
    }

    let backgroundSignal: Signal<Bool, NoError> = Signal { subscriber in
        subscriber.putNext(false)
        let observer = NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main, using: { _ in
            closeImpl?()
        })
        return ActionDisposable {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    let signal = combineLatest(queue: .mainQueue(), context.sharedContext.presentationData, dataSignal, editingPromise.get(), backgroundSignal)
    |> map { presentationData, data, editing, _ -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let locale = presentationData.strings.baseLanguageCode
        let (peers, unread) = data
        var entries: [AyuVaultEntry] = []
        entries.append(.add(i18n("Ayu.Vault.Add", locale)))
        for (index, peer) in peers.enumerated() {
            let count = unread[peer.id] ?? 0
            let label: String
            if editing {
                label = i18n("Ayu.Vault.Remove", locale)
            } else {
                label = count > 0 ? "\(count)" : ""
            }
            entries.append(.chat(index, peer, label, editing))
        }
        entries.append(.info(i18n(peers.isEmpty ? "Ayu.Vault.Empty" : "Ayu.Vault.Info", locale, ayuGramVaultBiometryName(locale: locale))))
        var rightButton: ItemListNavigationButton?
        if editing || !peers.isEmpty {
            rightButton = ItemListNavigationButton(content: .text(editing ? presentationData.strings.Common_Done : presentationData.strings.Common_Edit), style: editing ? .bold : .regular, enabled: true, action: {
                setEditing(!editingValue.with { $0 })
            })
        }
        let state = ItemListControllerState(presentationData: ItemListPresentationData(presentationData), title: .text(i18n("Ayu.Hidden.Title", locale)), leftNavigationButton: nil, rightNavigationButton: rightButton, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        return (state, (ItemListNodeState(presentationData: ItemListPresentationData(presentationData), entries: entries, style: .blocks), arguments))
    }

    let controller = ItemListController(context: context, state: signal)

    closeImpl = { [weak controller] in
        guard let controller, let navigationController = controller.navigationController as? NavigationController else {
            return
        }
        let controllers = navigationController.viewControllers
        guard let index = controllers.firstIndex(where: { $0 === controller }) else {
            return
        }
        navigationController.setViewControllers(Array(controllers.prefix(upTo: index)), animated: false)
    }

    selectImpl = { [weak controller] peer in
        if editingValue.with({ $0 }) {
            guard let wasMuted = AyuGramHiddenChats.shared.removeFromVault(peerId: peer.id.toInt64()) else {
                return
            }
            if !wasMuted {
                let _ = context.engine.peers.updatePeerMuteSetting(peerId: peer.id, threadId: nil, muteInterval: nil).startStandalone()
            }
            if AyuGramHiddenChats.shared.vaultPeerIds.isEmpty {
                setEditing(false)
            }
            return
        }
        guard let navigationController = controller?.navigationController as? NavigationController else {
            return
        }
        context.sharedContext.navigateToChatController(NavigateToChatControllerParams(navigationController: navigationController, context: context, chatLocation: .peer(peer)))
    }

    addImpl = { [weak controller] in
        guard let controller else {
            return
        }
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        let locale = presentationData.strings.baseLanguageCode
        let selection = context.sharedContext.makeContactMultiselectionController(ContactMultiselectionControllerParams(context: context, mode: .chatSelection(.init(title: i18n("Ayu.Vault.Add", locale), searchPlaceholder: presentationData.strings.ChatListFilter_AddChatsSearchPlaceholder, selectedChats: Set(), additionalCategories: nil, chatListFilters: nil)), filters: [], alwaysEnabled: true))
        selection.navigationPresentation = .modal
        let _ = (selection.result
        |> take(1)
        |> deliverOnMainQueue).startStandalone(next: { [weak selection] result in
            guard case let .result(ids, _) = result else {
                selection?.dismiss()
                return
            }
            let chosen = ids.compactMap { item -> EnginePeer.Id? in
                if case let .peer(id) = item, id != context.account.peerId {
                    return id
                }
                return nil
            }
            let _ = (context.engine.data.get(EngineDataMap(chosen.map(TelegramEngine.EngineData.Item.Peer.NotificationSettings.init(id:))))
            |> deliverOnMainQueue).startStandalone(next: { settings in
                for id in chosen {
                    var wasMuted = false
                    if let value = settings[id], case .muted = value.muteState {
                        wasMuted = true
                    }
                    if AyuGramHiddenChats.shared.addToVault(peerId: id.toInt64(), wasMuted: wasMuted), !wasMuted {
                        let _ = context.engine.peers.updatePeerMuteSetting(peerId: id, threadId: nil, muteInterval: Int32.max).startStandalone()
                    }
                }
                selection?.dismiss()
            })
        })
        (controller.navigationController as? NavigationController)?.pushViewController(selection)
    }

    return controller
}
