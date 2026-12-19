import Foundation
import UIKit
import Display
import SwiftSignalKit
import AccountContext
import TelegramPresentationData
import PresentationDataUtils
import ItemListUI
import SGItemListUI
import SGSimpleSettings
import SGStrings

private enum AyuProSection: Int32 {
    case doubleBottom, spyMode, translate, voiceChanger, gravityUI, duckMode, antiDelete, chatLock, scheduler, themes, folders, scripts, ayuSync, passport, privacy, advancedPrivacy, media, notifications, chatEnhancements, performance, developer
}

private enum AyuProToggle: Equatable {
    case doubleBottom, spyMode, autoTranslate, voiceChanger, gravityUI, duckMode, antiDelete, antiEdit, chatLock, scheduler, customTheme, advancedFolders, userScripts, ayuSync, passport, advancedPrivacy, mediaTools, notificationCenter, chatEnhancements, performanceMode, developerMode
}

private enum AyuProLink: Equatable {
    case doubleBottomSettings, spyModeSettings, translateSettings, voiceChangerSettings, gravityUISettings, duckModeSettings, antiDeleteSettings, chatLockSettings, schedulerSettings, themeDesigner, folderDesigner, scriptManager, ayuSyncSettings, passportManager, privacySettings, mediaToolsSettings, notificationSettings, chatEnhancementSettings, performanceSettings, developerSettings
    case page(AyuProPage)
}

private enum AyuProPage: Equatable {
    case main, privacy, tools, sync, advanced, developer

    var sections: [AyuProSection] {
        switch self {
        case .main:
            return [.doubleBottom, .spyMode, .translate, .voiceChanger, .gravityUI, .duckMode]
        case .privacy:
            return [.antiDelete, .chatLock, .advancedPrivacy]
        case .tools:
            return [.scheduler, .themes, .folders, .scripts, .media, .notifications, .chatEnhancements]
        case .sync:
            return [.ayuSync, .passport]
        case .advanced:
            return [.performance]
        case .developer:
            return [.developer]
        }
    }

    var titleKey: String {
        switch self {
        case .main: return "Ayu.Pro.Main"
        case .privacy: return "Ayu.Pro.Privacy"
        case .tools: return "Ayu.Pro.Tools"
        case .sync: return "Ayu.Pro.Sync"
        case .advanced: return "Ayu.Pro.Advanced"
        case .developer: return "Ayu.Pro.Developer"
        }
    }

    static let subpages: [AyuProPage] = [.privacy, .tools, .sync, .advanced, .developer]
}

private final class AyuProArguments {
    let toggle: (AyuProToggle, Bool) -> Void
    let open: (AyuProLink) -> Void

    init(toggle: @escaping (AyuProToggle, Bool) -> Void, open: @escaping (AyuProLink) -> Void) {
        self.toggle = toggle
        self.open = open
    }
}

private enum AyuProEntry: ItemListNodeEntry {
    case header(id: Int, section: AyuProSection, text: String)
    case toggle(id: Int, section: AyuProSection, key: AyuProToggle, symbol: String, tint: AyuScreenTint, title: String, subtitle: String?, value: Bool, enabled: Bool)
    case link(id: Int, section: AyuProSection, link: AyuProLink, symbol: String, tint: AyuScreenTint, title: String, label: String)
    case footer(id: Int, section: AyuProSection, text: String)

    var section: ItemListSectionId {
        switch self {
        case let .header(_, section, _), let .footer(_, section, _):
            return section.rawValue
        case let .toggle(_, section, _, _, _, _, _, _, _):
            return section.rawValue
        case let .link(_, section, _, _, _, _, _):
            return section.rawValue
        }
    }

    var stableId: Int {
        switch self {
        case let .header(id, _, _), let .footer(id, _, _):
            return id
        case let .toggle(id, _, _, _, _, _, _, _, _):
            return id
        case let .link(id, _, _, _, _, _, _):
            return id
        }
    }

    static func <(lhs: AyuProEntry, rhs: AyuProEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! AyuProArguments
        switch self {
        case let .header(_, _, text):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: text, sectionId: self.section)
        case let .toggle(_, _, key, symbol, tint, title, subtitle, value, enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, icon: ayuGramRowIcon(symbol, color: tint.color), title: title, text: subtitle, value: value, enabled: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { value in
                arguments.toggle(key, value)
            })
        case let .link(_, _, link, symbol, tint, title, label):
            let special: UIImage?
            switch link {
            case .themeDesigner:
                special = ayuGramFittedRowImage(UIImage(systemName: "paintbrush.fill"))
            case .folderDesigner:
                special = ayuGramFittedRowImage(UIImage(systemName: "folder.fill"))
            case .scriptManager:
                special = ayuGramFittedRowImage(PresentationResourcesSettings.settings)
            case .passportManager:
                special = ayuGramFittedRowImage(PresentationResourcesSettings.passport)
            default:
                special = nil
            }
            let icon = special ?? ayuGramRowIcon(symbol, color: tint.color)
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: icon, title: title, label: label, sectionId: self.section, style: .blocks, action: {
                arguments.open(link)
            })
        case let .footer(_, _, text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        }
    }
}

private func ayuProEntries(page: AyuProPage, data: PresentationData, pro: AyuGramProFeatureFlags) -> [AyuProEntry] {
    let all = ayuProAllEntries(data: data, pro: pro)
    let sections = Set(page.sections.map { $0.rawValue })
    return all.filter { sections.contains($0.section) }
}

private func ayuProAllEntries(data: PresentationData, pro: AyuGramProFeatureFlags) -> [AyuProEntry] {
    let locale = data.strings.baseLanguageCode
    func s(_ key: String) -> String {
        return i18n(key, locale)
    }
    var entries: [AyuProEntry] = []

    // Main page links
    let pageItems: [(AyuProPage, String, AyuScreenTint, String)] = [
        (AyuProPage.privacy, "lock.shield.fill", AyuScreenTint.green, ""),
        (AyuProPage.tools, "wrench.and.screwdriver.fill", AyuScreenTint.orange, ""),
        (AyuProPage.sync, "icloud.and.arrow.up.fill", AyuScreenTint.blue, ""),
        (AyuProPage.advanced, "gearshape.2.fill", AyuScreenTint.purple, ""),
        (AyuProPage.developer, "hammer.fill", AyuScreenTint.gray, "")
    ]
    for (index, item) in pageItems.enumerated() {
        entries.append(.link(id: 10 + index, section: .doubleBottom, link: .page(item.0), symbol: item.1, tint: item.2, title: s(item.0.titleKey), label: item.3))
    }

    // Double Bottom
    entries.append(.header(id: 100, section: .doubleBottom, text: s("Ayu.Pro.DoubleBottom")))
    entries.append(.toggle(id: 110, section: .doubleBottom, key: .doubleBottom, symbol: "square.on.square.dashed", tint: .purple, title: s("Ayu.Pro.DoubleBottom.Enable"), subtitle: s("Ayu.Pro.DoubleBottom.Info"), value: pro.doubleBottomEnabled, enabled: true))
    entries.append(.link(id: 120, section: .doubleBottom, link: .doubleBottomSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.DoubleBottom.Settings"), label: ""))
    entries.append(.footer(id: 130, section: .doubleBottom, text: s("Ayu.Pro.DoubleBottom.Footer")))

    // Spy Mode
    entries.append(.header(id: 200, section: .spyMode, text: s("Ayu.Pro.SpyMode")))
    entries.append(.toggle(id: 210, section: .spyMode, key: .spyMode, symbol: "eye.slash.fill", tint: .indigo, title: s("Ayu.Pro.SpyMode.Enable"), subtitle: s("Ayu.Pro.SpyMode.Info"), value: pro.spyModeEnabled, enabled: true))
    entries.append(.link(id: 220, section: .spyMode, link: .spyModeSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.SpyMode.Settings"), label: ""))
    entries.append(.footer(id: 230, section: .spyMode, text: s("Ayu.Pro.SpyMode.Footer")))

    // Auto-Translate
    entries.append(.header(id: 300, section: .translate, text: s("Ayu.Pro.Translate")))
    entries.append(.toggle(id: 310, section: .translate, key: .autoTranslate, symbol: "translate", tint: .teal, title: s("Ayu.Pro.Translate.Enable"), subtitle: s("Ayu.Pro.Translate.Info"), value: pro.autoTranslateEnabled, enabled: true))
    entries.append(.link(id: 320, section: .translate, link: .translateSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Translate.Settings"), label: pro.autoTranslateProvider.capitalized))
    entries.append(.footer(id: 330, section: .translate, text: s("Ayu.Pro.Translate.Footer")))

    // Voice Changer
    entries.append(.header(id: 400, section: .voiceChanger, text: s("Ayu.Pro.VoiceChanger")))
    entries.append(.toggle(id: 410, section: .voiceChanger, key: .voiceChanger, symbol: "waveform.circle.fill", tint: .pink, title: s("Ayu.Pro.VoiceChanger.Enable"), subtitle: s("Ayu.Pro.VoiceChanger.Info"), value: pro.voiceChangerEnabled, enabled: true))
    entries.append(.link(id: 420, section: .voiceChanger, link: .voiceChangerSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.VoiceChanger.Settings"), label: pro.voiceChangerPreset.capitalized))
    entries.append(.footer(id: 430, section: .voiceChanger, text: s("Ayu.Pro.VoiceChanger.Footer")))

    // Gravity UI
    entries.append(.header(id: 500, section: .gravityUI, text: s("Ayu.Pro.GravityUI")))
    entries.append(.toggle(id: 510, section: .gravityUI, key: .gravityUI, symbol: "circle.grid.3x3.fill", tint: .orange, title: s("Ayu.Pro.GravityUI.Enable"), subtitle: s("Ayu.Pro.GravityUI.Info"), value: pro.gravityUIEnabled, enabled: true))
    entries.append(.link(id: 520, section: .gravityUI, link: .gravityUISettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.GravityUI.Settings"), label: ""))
    entries.append(.footer(id: 530, section: .gravityUI, text: s("Ayu.Pro.GravityUI.Footer")))

    // Duck Mode
    entries.append(.header(id: 600, section: .duckMode, text: s("Ayu.Pro.DuckMode")))
    entries.append(.toggle(id: 610, section: .duckMode, key: .duckMode, symbol: "duck.fill", tint: .orange, title: s("Ayu.Pro.DuckMode.Enable"), subtitle: s("Ayu.Pro.DuckMode.Info"), value: pro.duckModeEnabled, enabled: true))
    entries.append(.link(id: 620, section: .duckMode, link: .duckModeSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.DuckMode.Settings"), label: pro.duckModeTrigger.capitalized))
    entries.append(.footer(id: 630, section: .duckMode, text: s("Ayu.Pro.DuckMode.Footer")))

    // Anti-Delete
    entries.append(.header(id: 700, section: .antiDelete, text: s("Ayu.Pro.AntiDelete")))
    entries.append(.toggle(id: 710, section: .antiDelete, key: .antiDelete, symbol: "trash.slash.fill", tint: .red, title: s("Ayu.Pro.AntiDelete.Enable"), subtitle: s("Ayu.Pro.AntiDelete.Info"), value: pro.antiDeleteEnabled, enabled: true))
    entries.append(.toggle(id: 715, section: .antiDelete, key: .antiEdit, symbol: "pencil.slash.fill", tint: .orange, title: s("Ayu.Pro.AntiEdit.Enable"), subtitle: s("Ayu.Pro.AntiEdit.Info"), value: pro.antiEditEnabled, enabled: true))
    entries.append(.link(id: 720, section: .antiDelete, link: .antiDeleteSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.AntiDelete.Settings"), label: ""))
    entries.append(.footer(id: 730, section: .antiDelete, text: s("Ayu.Pro.AntiDelete.Footer")))

    // Chat Lock
    entries.append(.header(id: 800, section: .chatLock, text: s("Ayu.Pro.ChatLock")))
    entries.append(.toggle(id: 810, section: .chatLock, key: .chatLock, symbol: "lock.fill", tint: .green, title: s("Ayu.Pro.ChatLock.Enable"), subtitle: s("Ayu.Pro.ChatLock.Info"), value: pro.chatLockEnabled, enabled: true))
    entries.append(.link(id: 820, section: .chatLock, link: .chatLockSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.ChatLock.Settings"), label: "\(pro.chatLockedChats.count)"))
    entries.append(.footer(id: 830, section: .chatLock, text: s("Ayu.Pro.ChatLock.Footer")))

    // Scheduler
    entries.append(.header(id: 900, section: .scheduler, text: s("Ayu.Pro.Scheduler")))
    entries.append(.toggle(id: 910, section: .scheduler, key: .scheduler, symbol: "calendar.badge.clock", tint: .blue, title: s("Ayu.Pro.Scheduler.Enable"), subtitle: s("Ayu.Pro.Scheduler.Info"), value: pro.schedulerEnabled, enabled: true))
    entries.append(.link(id: 920, section: .scheduler, link: .schedulerSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Scheduler.Settings"), label: ""))
    entries.append(.footer(id: 930, section: .scheduler, text: s("Ayu.Pro.Scheduler.Footer")))

    // Themes
    entries.append(.header(id: 1000, section: .themes, text: s("Ayu.Pro.Themes")))
    entries.append(.toggle(id: 1010, section: .themes, key: .customTheme, symbol: "paintbrush.fill", tint: .pink, title: s("Ayu.Pro.Themes.Enable"), subtitle: s("Ayu.Pro.Themes.Info"), value: pro.customThemeEnabled, enabled: true))
    entries.append(.link(id: 1020, section: .themes, link: .themeDesigner, symbol: "paintpalette.fill", tint: .purple, title: s("Ayu.Pro.Themes.Designer"), label: "\(pro.customThemes.count)"))
    entries.append(.footer(id: 1030, section: .themes, text: s("Ayu.Pro.Themes.Footer")))

    // Advanced Folders
    entries.append(.header(id: 1100, section: .folders, text: s("Ayu.Pro.Folders")))
    entries.append(.toggle(id: 1110, section: .folders, key: .advancedFolders, symbol: "folder.fill.badge.gearshape", tint: .indigo, title: s("Ayu.Pro.Folders.Enable"), subtitle: s("Ayu.Pro.Folders.Info"), value: pro.advancedFoldersEnabled, enabled: true))
    entries.append(.link(id: 1120, section: .folders, link: .folderDesigner, symbol: "folder.badge.plus", tint: .blue, title: s("Ayu.Pro.Folders.Designer"), label: "\(pro.advancedFoldersSmartRules.count)"))
    entries.append(.footer(id: 1130, section: .folders, text: s("Ayu.Pro.Folders.Footer")))

    // User Scripts
    entries.append(.header(id: 1200, section: .scripts, text: s("Ayu.Pro.Scripts")))
    entries.append(.toggle(id: 1210, section: .scripts, key: .userScripts, symbol: "curlybraces", tint: .teal, title: s("Ayu.Pro.Scripts.Enable"), subtitle: s("Ayu.Pro.Scripts.Info"), value: pro.userScriptsEnabled, enabled: true))
    entries.append(.link(id: 1220, section: .scripts, link: .scriptManager, symbol: "doc.text.fill", tint: .blue, title: s("Ayu.Pro.Scripts.Manager"), label: "\(pro.userScriptsCustomScripts.count)"))
    entries.append(.footer(id: 1230, section: .scripts, text: s("Ayu.Pro.Scripts.Footer")))

    // AyuSync
    entries.append(.header(id: 1300, section: .ayuSync, text: s("Ayu.Pro.AyuSync")))
    entries.append(.toggle(id: 1310, section: .ayuSync, key: .ayuSync, symbol: "arrow.triangle.2.circlepath.icloud.fill", tint: .blue, title: s("Ayu.Pro.AyuSync.Enable"), subtitle: s("Ayu.Pro.AyuSync.Info"), value: pro.ayuSyncEnabled, enabled: true))
    entries.append(.link(id: 1320, section: .ayuSync, link: .ayuSyncSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.AyuSync.Settings"), label: pro.ayuSyncProvider.capitalized))
    entries.append(.footer(id: 1330, section: .ayuSync, text: s("Ayu.Pro.AyuSync.Footer")))

    // Passport
    entries.append(.header(id: 1400, section: .passport, text: s("Ayu.Pro.Passport")))
    entries.append(.toggle(id: 1410, section: .passport, key: .passport, symbol: "person.badge.key.fill", tint: .purple, title: s("Ayu.Pro.Passport.Enable"), subtitle: s("Ayu.Pro.Passport.Info"), value: pro.passportEnabled, enabled: true))
    entries.append(.link(id: 1420, section: .passport, link: .passportManager, symbol: "doc.fill", tint: .blue, title: s("Ayu.Pro.Passport.Manager"), label: "\(pro.passportDocuments.count)"))
    entries.append(.footer(id: 1430, section: .passport, text: s("Ayu.Pro.Passport.Footer")))

    // Advanced Privacy
    entries.append(.header(id: 1500, section: .privacy, text: s("Ayu.Pro.Privacy")))
    entries.append(.toggle(id: 1510, section: .privacy, key: .advancedPrivacy, symbol: "hand.raised.fill", tint: .gray, title: s("Ayu.Pro.Privacy.Enable"), subtitle: s("Ayu.Pro.Privacy.Info"), value: pro.advancedPrivacyEnabled, enabled: true))
    entries.append(.link(id: 1520, section: .privacy, link: .privacySettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Privacy.Settings"), label: ""))
    entries.append(.footer(id: 1530, section: .privacy, text: s("Ayu.Pro.Privacy.Footer")))

    // Media Tools
    entries.append(.header(id: 1600, section: .media, text: s("Ayu.Pro.Media")))
    entries.append(.toggle(id: 1610, section: .media, key: .mediaTools, symbol: "photo.fill.on.rectangle.fill", tint: .green, title: s("Ayu.Pro.Media.Enable"), subtitle: s("Ayu.Pro.Media.Info"), value: pro.mediaToolsEnabled, enabled: true))
    entries.append(.link(id: 1620, section: .media, link: .mediaToolsSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Media.Settings"), label: pro.mediaToolsDownloadQuality.capitalized))
    entries.append(.footer(id: 1630, section: .media, text: s("Ayu.Pro.Media.Footer")))

    // Notification Center
    entries.append(.header(id: 1700, section: .notifications, text: s("Ayu.Pro.Notifications")))
    entries.append(.toggle(id: 1710, section: .notifications, key: .notificationCenter, symbol: "bell.badge.fill", tint: .orange, title: s("Ayu.Pro.Notifications.Enable"), subtitle: s("Ayu.Pro.Notifications.Info"), value: pro.notificationCenterEnabled, enabled: true))
    entries.append(.link(id: 1720, section: .notifications, link: .notificationSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Notifications.Settings"), label: "\(pro.notificationCenterFilters.count)"))
    entries.append(.footer(id: 1730, section: .notifications, text: s("Ayu.Pro.Notifications.Footer")))

    // Chat Enhancements
    entries.append(.header(id: 1800, section: .chatEnhancements, text: s("Ayu.Pro.ChatEnhancements")))
    entries.append(.toggle(id: 1810, section: .chatEnhancements, key: .chatEnhancements, symbol: "bubble.left.and.bubble.right.fill", tint: .blue, title: s("Ayu.Pro.ChatEnhancements.Enable"), subtitle: s("Ayu.Pro.ChatEnhancements.Info"), value: pro.chatEnhancementsEnabled, enabled: true))
    entries.append(.link(id: 1820, section: .chatEnhancements, link: .chatEnhancementSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.ChatEnhancements.Settings"), label: ""))
    entries.append(.footer(id: 1830, section: .chatEnhancements, text: s("Ayu.Pro.ChatEnhancements.Footer")))

    // Performance
    entries.append(.header(id: 1900, section: .performance, text: s("Ayu.Pro.Performance")))
    entries.append(.toggle(id: 1910, section: .performance, key: .performanceMode, symbol: "speedometer", tint: .green, title: s("Ayu.Pro.Performance.Enable"), subtitle: s("Ayu.Pro.Performance.Info"), value: pro.performanceMode != "balanced", enabled: true))
    entries.append(.link(id: 1920, section: .performance, link: .performanceSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Performance.Settings"), label: pro.performanceMode.capitalized))
    entries.append(.footer(id: 1930, section: .performance, text: s("Ayu.Pro.Performance.Footer")))

    // Developer
    entries.append(.header(id: 2000, section: .developer, text: s("Ayu.Pro.Developer")))
    entries.append(.toggle(id: 2010, section: .developer, key: .developerMode, symbol: "hammer.fill", tint: .gray, title: s("Ayu.Pro.Developer.Enable"), subtitle: s("Ayu.Pro.Developer.Info"), value: pro.developerMode, enabled: true))
    entries.append(.link(id: 2020, section: .developer, link: .developerSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Developer.Settings"), label: ""))
    entries.append(.footer(id: 2030, section: .developer, text: s("Ayu.Pro.Developer.Footer")))

    return entries
}

private func ayuProApplyToggle(context: AccountContext, key: AyuProToggle, value: Bool, present: @escaping (ViewController) -> Void) {
    let settings = AyuGramSettings.shared
    switch key {
    case .doubleBottom: settings.updateProFeatures { $0.doubleBottomEnabled = value }
    case .spyMode: settings.updateProFeatures { $0.spyModeEnabled = value }
    case .autoTranslate: settings.updateProFeatures { $0.autoTranslateEnabled = value }
    case .voiceChanger: settings.updateProFeatures { $0.voiceChangerEnabled = value }
    case .gravityUI: settings.updateProFeatures { $0.gravityUIEnabled = value }
    case .duckMode: settings.updateProFeatures { $0.duckModeEnabled = value }
    case .antiDelete: settings.updateProFeatures { $0.antiDeleteEnabled = value }
    case .antiEdit: settings.updateProFeatures { $0.antiEditEnabled = value }
    case .chatLock: settings.updateProFeatures { $0.chatLockEnabled = value }
    case .scheduler: settings.updateProFeatures { $0.schedulerEnabled = value }
    case .customTheme: settings.updateProFeatures { $0.customThemeEnabled = value }
    case .advancedFolders: settings.updateProFeatures { $0.advancedFoldersEnabled = value }
    case .userScripts: settings.updateProFeatures { $0.userScriptsEnabled = value }
    case .ayuSync: settings.updateProFeatures { $0.ayuSyncEnabled = value }
    case .passport: settings.updateProFeatures { $0.passportEnabled = value }
    case .advancedPrivacy: settings.updateProFeatures { $0.advancedPrivacyEnabled = value }
    case .mediaTools: settings.updateProFeatures { $0.mediaToolsEnabled = value }
    case .notificationCenter: settings.updateProFeatures { $0.notificationCenterEnabled = value }
    case .chatEnhancements: settings.updateProFeatures { $0.chatEnhancementsEnabled = value }
    case .performanceMode:
        settings.updateProFeatures { $0.performanceMode = value ? "performance" : "balanced" }
    case .developerMode: settings.updateProFeatures { $0.developerMode = value }
    }
}

private func ayuProOpenLink(context: AccountContext, link: AyuProLink, push: @escaping (ViewController) -> Void, present: @escaping (ViewController) -> Void) {
    switch link {
    case .doubleBottomSettings:
        push(ayuGramDoubleBottomController(context: context))
    case .spyModeSettings:
        push(ayuGramSpyModeController(context: context))
    case .translateSettings:
        push(ayuGramTranslateController(context: context))
    case .voiceChangerSettings:
        push(ayuGramVoiceChangerController(context: context))
    case .gravityUISettings:
        push(ayuGramGravityUIController(context: context))
    case .duckModeSettings:
        push(ayuGramDuckModeController(context: context))
    case .antiDeleteSettings:
        push(ayuGramAntiDeleteController(context: context))
    case .chatLockSettings:
        push(ayuGramChatLockController(context: context))
    case .schedulerSettings:
        push(ayuGramSchedulerController(context: context))
    case .themeDesigner:
        push(ayuGramThemeDesignerController(context: context))
    case .folderDesigner:
        push(ayuGramFolderDesignerController(context: context))
    case .scriptManager:
        push(ayuGramScriptManagerController(context: context))
    case .ayuSyncSettings:
        push(ayuGramAyuSyncController(context: context))
    case .passportManager:
        push(ayuGramPassportController(context: context))
    case .privacySettings:
        push(ayuGramAdvancedPrivacyController(context: context))
    case .mediaToolsSettings:
        push(ayuGramMediaToolsController(context: context))
    case .notificationSettings:
        push(ayuGramNotificationCenterController(context: context))
    case .chatEnhancementSettings:
        push(ayuGramChatEnhancementController(context: context))
    case .performanceSettings:
        push(ayuGramPerformanceController(context: context))
    case .developerSettings:
        push(ayuGramDeveloperController(context: context))
    case let .page(page):
        push(ayuGramProFeaturesScreen(context: context, page: page))
    }
}

public func ayuGramProFeaturesScreen(context: AccountContext) -> ViewController {
    return ayuGramProFeaturesScreen(context: context, page: .main)
}

private func ayuGramProFeaturesScreen(context: AccountContext, page: AyuProPage) -> ViewController {
    var pushController: ((ViewController) -> Void)?
    var presentController: ((ViewController) -> Void)?
    let changes = Signal<Int, NoError> { subscriber in
        subscriber.putNext(0)
        let observer = NotificationCenter.default.addObserver(forName: AyuGramSettings.didChange, object: nil, queue: .main) { _ in
            subscriber.putNext(0)
        }
        return ActionDisposable {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    let arguments = AyuProArguments(toggle: { key, value in
        ayuProApplyToggle(context: context, key: key, value: value, present: { presentController?($0) })
    }, open: { link in
        ayuProOpenLink(context: context, link: link, push: { pushController?($0) }, present: { presentController?($0) })
    })
    let signal = combineLatest(context.sharedContext.presentationData, changes)
    |> deliverOnMainQueue
    |> map { data, _ -> (ItemListControllerState, (ItemListNodeState, AyuProArguments)) in
        let pro = AyuGramSettings.shared.proFeatures
        let entries = ayuProEntries(page: page, data: data, pro: pro)
        let state = ItemListControllerState(presentationData: ItemListPresentationData(data), title: .text(page == .main ? "" : i18n(page.titleKey, data.strings.baseLanguageCode)), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: data.strings.Common_Back))
        let listState = ItemListNodeState(presentationData: ItemListPresentationData(data), entries: entries, style: .blocks, animateChanges: true)
        return (state, (listState, arguments))
    }
    let controller = ItemListController(context: context, state: signal)
    pushController = { [weak controller] next in
        (controller?.navigationController as? NavigationController)?.pushViewController(next)
    }
    presentController = { [weak controller] next in
        controller?.present(next, in: .window(.root))
    }
    return controller
}

// Placeholder controllers for each feature
private func ayuGramDoubleBottomController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.DoubleBottom", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.DoubleBottom.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramSpyModeController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.SpyMode", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.SpyMode.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramTranslateController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Translate", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Translate.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramVoiceChangerController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.VoiceChanger", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.VoiceChanger.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramGravityUIController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.GravityUI", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.GravityUI.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramDuckModeController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.DuckMode", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.DuckMode.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramAntiDeleteController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.AntiDelete", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.AntiDelete.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramChatLockController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.ChatLock", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.ChatLock.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramSchedulerController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Scheduler", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Scheduler.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramThemeDesignerController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Themes.Designer", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Themes.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramFolderDesignerController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Folders.Designer", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Folders.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramScriptManagerController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Scripts.Manager", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Scripts.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramAyuSyncController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.AyuSync", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.AyuSync.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramPassportController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Passport", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Passport.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramAdvancedPrivacyController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Privacy", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Privacy.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramMediaToolsController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Media", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Media.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramNotificationCenterController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Notifications", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Notifications.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramChatEnhancementController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.ChatEnhancements", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.ChatEnhancements.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramPerformanceController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Performance", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Performance.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}

private func ayuGramDeveloperController(context: AccountContext) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    return textAlertController(context: context, title: i18n("Ayu.Pro.Developer", presentationData.strings.baseLanguageCode), text: i18n("Ayu.Pro.Developer.ComingSoon", presentationData.strings.baseLanguageCode), actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})])
}